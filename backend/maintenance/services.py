from django.contrib.auth import get_user_model
from django.core.exceptions import PermissionDenied, ValidationError
from django.db import transaction
from django.utils import timezone

from .models import Notification, ServiceRequest, StatusHistory

User = get_user_model()

# Canonical workflow chain from the capstone brief:
# Submitted -> Under Review -> Assigned -> In Progress -> Completed -> Closed
ALLOWED_TRANSITIONS = {
    ServiceRequest.Status.SUBMITTED: {ServiceRequest.Status.UNDER_REVIEW},
    ServiceRequest.Status.UNDER_REVIEW: {ServiceRequest.Status.ASSIGNED},
    ServiceRequest.Status.ASSIGNED: {ServiceRequest.Status.IN_PROGRESS},
    ServiceRequest.Status.IN_PROGRESS: {ServiceRequest.Status.COMPLETED},
    ServiceRequest.Status.COMPLETED: {ServiceRequest.Status.CLOSED},
    ServiceRequest.Status.CLOSED: set(),
}


def _notify(recipient, service_request, title: str, message: str):
    if recipient is None:
        return
    Notification.objects.create(
        recipient=recipient,
        service_request=service_request,
        title=title,
        message=message,
    )


def _notify_admins(service_request, title: str, message: str, exclude_user_id=None):
    admins = User.objects.filter(role=User.Role.ADMIN, is_active=True)
    if exclude_user_id:
        admins = admins.exclude(pk=exclude_user_id)
    notifications = [
        Notification(
            recipient=admin,
            service_request=service_request,
            title=title,
            message=message,
        )
        for admin in admins
    ]
    if notifications:
        Notification.objects.bulk_create(notifications)


@transaction.atomic
def create_service_request(*, requester, room, category, title, description, priority=None):
    """Creates a new request in SUBMITTED state with an initial audit log entry."""
    service_request = ServiceRequest.objects.create(
        requester=requester,
        room=room,
        category=category,
        title=title,
        description=description,
        priority=priority or ServiceRequest.Priority.MEDIUM,
        status=ServiceRequest.Status.SUBMITTED,
    )

    StatusHistory.objects.create(
        service_request=service_request,
        from_status="",
        to_status=ServiceRequest.Status.SUBMITTED,
        changed_by=requester,
        remarks="Request submitted.",
    )

    _notify_admins(
        service_request,
        title=f"New Request {service_request.ticket_number}",
        message=(
            f"{requester.full_name} reported '{service_request.title}' "
            f"in {room.building.code} {room.room_number}."
        ),
        exclude_user_id=requester.pk,
    )
    return service_request


@transaction.atomic
def assign_service_request(
    *, service_request: ServiceRequest, technician, actor, priority=None, remarks: str = ""
):
    """
    Assigns a Technician and optional Priority to a request.
    - Allowed when status is UNDER_REVIEW (transitions to ASSIGNED).
    - Also allows reassigning a technician while already in ASSIGNED state.
    - Only Maintenance Administrators may assign requests.
    """
    if not actor.is_maintenance_admin:
        raise PermissionDenied("Only Maintenance Administrators can assign technicians.")

    if not technician.is_technician or not technician.is_active:
        raise ValidationError("Selected user must be an active Technician.")

    if service_request.status not in {
        ServiceRequest.Status.UNDER_REVIEW,
        ServiceRequest.Status.ASSIGNED,
    }:
        raise ValidationError(
            "Requests must be in 'Under Review' (or already 'Assigned') before assigning a technician."
        )

    previous_status = service_request.status
    service_request.assigned_technician = technician
    service_request.assigned_at = timezone.now()
    if priority:
        service_request.priority = priority
    service_request.status = ServiceRequest.Status.ASSIGNED
    service_request.save(
        update_fields=[
            "assigned_technician",
            "assigned_at",
            "priority",
            "status",
            "updated_at",
        ]
    )

    default_remark = (
        f"Assigned to {technician.full_name} (Priority: {service_request.get_priority_display()})."
    )
    StatusHistory.objects.create(
        service_request=service_request,
        from_status=previous_status,
        to_status=ServiceRequest.Status.ASSIGNED,
        changed_by=actor,
        remarks=remarks or default_remark,
    )

    _notify(
        technician,
        service_request,
        title=f"Assigned: {service_request.ticket_number}",
        message=(
            f"You were assigned '{service_request.title}' at "
            f"{service_request.room} (Priority: {service_request.get_priority_display()})."
        ),
    )
    if service_request.requester_id != actor.pk:
        _notify(
            service_request.requester,
            service_request,
            title=f"Technician Assigned ({service_request.ticket_number})",
            message=f"Your request has been assigned to {technician.full_name}.",
        )
    return service_request


@transaction.atomic
def transition_service_request(
    *,
    service_request: ServiceRequest,
    to_status: str,
    actor,
    remarks: str = "",
    work_notes: str = None,
):
    """
    Validates role authorization and workflow state transitions, updates the
    ServiceRequest, records an immutable StatusHistory entry, and creates
    appropriate in-app notifications.
    """
    current_status = service_request.status
    allowed_next = ALLOWED_TRANSITIONS.get(current_status, set())

    if to_status not in allowed_next:
        allowed_labels = ", ".join(sorted(allowed_next)) or "none (terminal state)"
        raise ValidationError(
            f"Invalid status transition from '{current_status}' to '{to_status}'. "
            f"Allowed next status: {allowed_labels}."
        )

    # UNDER_REVIEW -> ASSIGNED must go through assign_service_request so a technician is attached.
    if to_status == ServiceRequest.Status.ASSIGNED:
        raise ValidationError(
            "Use the assignment action to transition a request to 'Assigned' with a technician."
        )

    # Role-based authorization checks per transition
    if to_status == ServiceRequest.Status.UNDER_REVIEW:
        if not actor.is_maintenance_admin:
            raise PermissionDenied("Only Maintenance Administrators can mark requests Under Review.")

    elif to_status in {ServiceRequest.Status.IN_PROGRESS, ServiceRequest.Status.COMPLETED}:
        is_assigned_tech = (
            actor.is_technician
            and service_request.assigned_technician_id == actor.pk
        )
        if not (is_assigned_tech or actor.is_maintenance_admin):
            raise PermissionDenied(
                "Only the assigned technician or an administrator can update work progress."
            )

    elif to_status == ServiceRequest.Status.CLOSED:
        is_owner = service_request.requester_id == actor.pk
        if not (is_owner or actor.is_maintenance_admin):
            raise PermissionDenied(
                "Only the requester or an administrator can acknowledge and close a completed request."
            )

    update_fields = ["status", "updated_at"]

    if work_notes is not None and work_notes.strip():
        service_request.work_notes = work_notes.strip()
        update_fields.append("work_notes")

    if to_status == ServiceRequest.Status.COMPLETED:
        if not (service_request.work_notes or "").strip():
            raise ValidationError(
                "Work notes describing the completed maintenance are required before marking Completed."
            )
        service_request.completed_at = timezone.now()
        update_fields.append("completed_at")

    if to_status == ServiceRequest.Status.CLOSED:
        service_request.closed_at = timezone.now()
        update_fields.append("closed_at")

    service_request.status = to_status
    service_request.save(update_fields=update_fields)

    StatusHistory.objects.create(
        service_request=service_request,
        from_status=current_status,
        to_status=to_status,
        changed_by=actor,
        remarks=remarks or f"Status changed to {service_request.get_status_display()}.",
    )

    # Generate role-appropriate notifications
    if to_status == ServiceRequest.Status.UNDER_REVIEW:
        _notify(
            service_request.requester,
            service_request,
            title=f"Under Review: {service_request.ticket_number}",
            message="Your maintenance request is now under administrative review.",
        )
    elif to_status == ServiceRequest.Status.IN_PROGRESS:
        _notify(
            service_request.requester,
            service_request,
            title=f"Work Started: {service_request.ticket_number}",
            message=f"{actor.full_name} has started working on your request.",
        )
    elif to_status == ServiceRequest.Status.COMPLETED:
        _notify(
            service_request.requester,
            service_request,
            title=f"Work Completed: {service_request.ticket_number}",
            message="Maintenance work is complete. Please review and acknowledge resolution.",
        )
        _notify_admins(
            service_request,
            title=f"Completed: {service_request.ticket_number}",
            message=f"{actor.full_name} marked '{service_request.title}' as completed.",
            exclude_user_id=actor.pk,
        )
    elif to_status == ServiceRequest.Status.CLOSED:
        if service_request.assigned_technician_id and service_request.assigned_technician_id != actor.pk:
            _notify(
                service_request.assigned_technician,
                service_request,
                title=f"Closed: {service_request.ticket_number}",
                message=f"Resolution acknowledged and closed by {actor.full_name}.",
            )
        if service_request.requester_id != actor.pk:
            _notify(
                service_request.requester,
                service_request,
                title=f"Closed: {service_request.ticket_number}",
                message="Your maintenance request has been closed.",
            )

    return service_request
