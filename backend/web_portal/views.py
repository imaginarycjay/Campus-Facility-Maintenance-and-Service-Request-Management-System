import csv
from datetime import timedelta

from django.contrib import messages
from django.contrib.auth import authenticate, get_user_model, login, logout, update_session_auth_hash
from django.core.exceptions import PermissionDenied as DjangoPermissionDenied
from django.core.exceptions import ValidationError as DjangoValidationError
from django.core.paginator import Paginator
from django.db.models import Count, Q
from django.http import HttpResponse
from django.shortcuts import get_object_or_404, redirect, render
from django.utils import timezone
from django.utils.http import url_has_allowed_host_and_scheme
from django.views.decorators.http import require_POST

from facilities.models import Building, MaintenanceCategory, Room
from maintenance.models import Notification, RequestAttachment, ServiceRequest, StatusHistory
from maintenance.services import assign_service_request, transition_service_request
from maintenance.views import build_report_summary_data

from .decorators import admin_portal_required
from .forms import (
    AssignTechnicianForm,
    AttachmentUploadForm,
    BuildingForm,
    CategoryForm,
    PortalLoginForm,
    PortalPasswordChangeForm,
    ProfileUpdateForm,
    RoomForm,
)

User = get_user_model()


def portal_login(request):
    """Session-based login restricted exclusively to Maintenance Administrators."""
    if request.user.is_authenticated and request.user.is_maintenance_admin:
        return redirect("portal-dashboard")

    form = PortalLoginForm(request.POST or None)
    next_url = request.GET.get("next") or request.POST.get("next") or ""

    if request.method == "POST" and form.is_valid():
        username = form.cleaned_data["username"]
        password = form.cleaned_data["password"]
        user = authenticate(request, username=username, password=password)

        if user is None:
            messages.error(request, "Invalid username or password.")
        elif not user.is_active:
            messages.error(request, "This account is inactive.")
        elif not user.is_maintenance_admin:
            messages.error(
                request,
                "The web portal is restricted to Maintenance Administrators. "
                "Requesters and Technicians should sign in through the Diortho mobile app.",
            )
        else:
            login(request, user)
            if next_url and url_has_allowed_host_and_scheme(
                next_url, allowed_hosts={request.get_host()}, require_https=request.is_secure()
            ):
                return redirect(next_url)
            return redirect("portal-dashboard")

    return render(
        request,
        "web_portal/login.html",
        {"form": form, "next": next_url},
    )


def portal_logout(request):
    """Ends the administrator's Django session and handles cold-start GET reloads gracefully."""
    if request.method == "POST":
        logout(request)
        messages.info(request, "You have been signed out of the Admin Web Portal.")
        return redirect("portal-login")
    if request.user.is_authenticated and request.user.is_maintenance_admin:
        messages.info(request, "Session refreshed — please click Sign Out again.")
        return redirect("portal-dashboard")
    return redirect("portal-login")


@admin_portal_required
def dashboard(request):
    """Executive overview: KPI counts, technician workload, activity feed, and resolution gauge."""
    summary = build_report_summary_data()
    queue_filter = request.GET.get("queue", "").strip().lower()

    unresolved_qs = (
        ServiceRequest.objects.select_related(
            "room", "room__building", "category", "requester", "assigned_technician"
        )
        .exclude(status__in=[ServiceRequest.Status.COMPLETED, ServiceRequest.Status.CLOSED])
    )
    if queue_filter == "pending":
        unresolved_qs = unresolved_qs.filter(
            status__in=[ServiceRequest.Status.SUBMITTED, ServiceRequest.Status.UNDER_REVIEW]
        )
    elif queue_filter == "active":
        unresolved_qs = unresolved_qs.filter(
            status__in=[ServiceRequest.Status.ASSIGNED, ServiceRequest.Status.IN_PROGRESS]
        )
    else:
        queue_filter = ""

    recent_unresolved = unresolved_qs.order_by("-created_at", "-id")[:8]

    active_jobs_count = summary["assigned_count"] + summary["in_progress_count"]
    resolved_count = summary["completed_count"] + summary["closed_count"]
    total_requests = summary["total_requests"]
    resolution_rate_pct = round((resolved_count / total_requests) * 100) if total_requests else 0
    arc_length = 276.46
    gauge_dash_offset = f"{arc_length * (1 - (resolution_rate_pct / 100.0)):.2f}"

    recent_7d_count = ServiceRequest.objects.filter(
        created_at__gte=timezone.now() - timedelta(days=7)
    ).count()
    recent_activity = StatusHistory.objects.select_related(
        "service_request", "changed_by"
    ).order_by("-changed_at", "-id")[:5]
    active_buildings_count = Building.objects.filter(is_active=True).count()

    return render(
        request,
        "web_portal/dashboard.html",
        {
            "active_nav": "dashboard",
            "summary": summary,
            "recent_unresolved": recent_unresolved,
            "queue_filter": queue_filter,
            "updated_at": timezone.localtime(),
            "recent_7d_count": recent_7d_count,
            "active_jobs_count": active_jobs_count,
            "resolved_count": resolved_count,
            "resolution_rate_pct": resolution_rate_pct,
            "gauge_dash_offset": gauge_dash_offset,
            "recent_activity": recent_activity,
            "active_buildings_count": active_buildings_count,
        },
    )


@admin_portal_required
def request_list(request):
    """Filterable, searchable, and paginated queue of all service requests."""
    qs = ServiceRequest.objects.select_related(
        "room", "room__building", "category", "requester", "assigned_technician"
    )

    selected_status = request.GET.get("status", "").strip()
    selected_priority = request.GET.get("priority", "").strip()
    selected_category = request.GET.get("category", "").strip()
    selected_building = request.GET.get("building", "").strip()
    selected_technician = request.GET.get("technician", "").strip()
    search_query = request.GET.get("q", "").strip()

    if selected_status:
        qs = qs.filter(status=selected_status)
    if selected_priority:
        qs = qs.filter(priority=selected_priority)
    if selected_category:
        qs = qs.filter(category_id=selected_category)
    if selected_building:
        qs = qs.filter(room__building_id=selected_building)
    if selected_technician:
        qs = qs.filter(assigned_technician_id=selected_technician)
    if search_query:
        qs = qs.filter(
            Q(ticket_number__icontains=search_query)
            | Q(title__icontains=search_query)
            | Q(description__icontains=search_query)
            | Q(room__room_number__icontains=search_query)
            | Q(room__building__code__icontains=search_query)
            | Q(room__building__name__icontains=search_query)
        )

    paginator = Paginator(qs, 15)
    page_obj = paginator.get_page(request.GET.get("page"))

    query_params = request.GET.copy()
    query_params.pop("page", None)

    return render(
        request,
        "web_portal/request_list.html",
        {
            "active_nav": "requests",
            "page_obj": page_obj,
            "buildings": Building.objects.all(),
            "categories": MaintenanceCategory.objects.all(),
            "technicians": User.objects.filter(role=User.Role.TECHNICIAN, is_active=True).order_by(
                "first_name", "last_name"
            ),
            "status_choices": ServiceRequest.Status.choices,
            "priority_choices": ServiceRequest.Priority.choices,
            "selected_status": selected_status,
            "selected_priority": selected_priority,
            "selected_category": selected_category,
            "selected_building": selected_building,
            "selected_technician": selected_technician,
            "search_query": search_query,
            "query_string": query_params.urlencode(),
        },
    )


@admin_portal_required
def request_detail(request, pk: int):
    """Full ticket details, photo evidence gallery, workflow actions, and audit history."""
    sr = get_object_or_404(
        ServiceRequest.objects.select_related(
            "room", "room__building", "category", "requester", "assigned_technician"
        ).prefetch_related(
            "attachments__uploaded_by",
            "status_history__changed_by",
        ),
        pk=pk,
    )

    assign_form = AssignTechnicianForm(
        initial={
            "technician": sr.assigned_technician,
            "priority": sr.priority,
        }
    )
    attachment_form = AttachmentUploadForm()

    before_attachments = [
        att for att in sr.attachments.all() if att.attachment_type == RequestAttachment.AttachmentType.BEFORE
    ]
    after_attachments = [
        att for att in sr.attachments.all() if att.attachment_type == RequestAttachment.AttachmentType.AFTER
    ]

    return render(
        request,
        "web_portal/request_detail.html",
        {
            "active_nav": "requests",
            "sr": sr,
            "assign_form": assign_form,
            "attachment_form": attachment_form,
            "before_attachments": before_attachments,
            "after_attachments": after_attachments,
        },
    )


def _flash_service_error(request, exc):
    msg = exc.messages[0] if hasattr(exc, "messages") and exc.messages else str(exc)
    messages.error(request, msg)


@admin_portal_required
@require_POST
def request_review(request, pk: int):
    """Transitions SUBMITTED -> UNDER_REVIEW via the shared service layer."""
    sr = get_object_or_404(ServiceRequest, pk=pk)
    remarks = request.POST.get("remarks", "").strip()
    try:
        transition_service_request(
            service_request=sr,
            to_status=ServiceRequest.Status.UNDER_REVIEW,
            actor=request.user,
            remarks=remarks,
        )
        messages.success(request, f"{sr.ticket_number} moved to Under Review.")
    except (DjangoValidationError, DjangoPermissionDenied) as exc:
        _flash_service_error(request, exc)
    return redirect("portal-request-detail", pk=sr.pk)


@admin_portal_required
@require_POST
def request_assign(request, pk: int):
    """Assigns or reassigns a Technician and Priority via the shared service layer."""
    sr = get_object_or_404(ServiceRequest, pk=pk)
    form = AssignTechnicianForm(request.POST)
    if not form.is_valid():
        messages.error(request, "Please select a valid technician and priority.")
        return redirect("portal-request-detail", pk=sr.pk)

    try:
        assign_service_request(
            service_request=sr,
            technician=form.cleaned_data["technician"],
            actor=request.user,
            priority=form.cleaned_data["priority"],
            remarks=form.cleaned_data.get("remarks", ""),
        )
        messages.success(
            request,
            f"{sr.ticket_number} assigned to {form.cleaned_data['technician'].full_name}.",
        )
    except (DjangoValidationError, DjangoPermissionDenied) as exc:
        _flash_service_error(request, exc)
    return redirect("portal-request-detail", pk=sr.pk)


@admin_portal_required
@require_POST
def request_transition(request, pk: int):
    """Executes IN_PROGRESS, COMPLETED, or CLOSED transitions via the shared service layer."""
    sr = get_object_or_404(ServiceRequest, pk=pk)
    to_status = request.POST.get("to_status", "").strip()
    remarks = request.POST.get("remarks", "").strip()
    work_notes = request.POST.get("work_notes")
    try:
        transition_service_request(
            service_request=sr,
            to_status=to_status,
            actor=request.user,
            remarks=remarks,
            work_notes=work_notes,
        )
        messages.success(request, f"{sr.ticket_number} updated to {sr.get_status_display()}.")
    except (DjangoValidationError, DjangoPermissionDenied) as exc:
        _flash_service_error(request, exc)
    return redirect("portal-request-detail", pk=sr.pk)


@admin_portal_required
@require_POST
def request_upload_attachment(request, pk: int):
    """Allows Maintenance Admins to attach Before/After photos from the web portal."""
    sr = get_object_or_404(ServiceRequest, pk=pk)
    form = AttachmentUploadForm(request.POST, request.FILES)
    if form.is_valid():
        attachment = form.save(commit=False)
        attachment.service_request = sr
        attachment.uploaded_by = request.user
        attachment.save()
        messages.success(request, "Photographic evidence uploaded.")
    else:
        for errs in form.errors.values():
            for err in errs:
                messages.error(request, err)
    return redirect("portal-request-detail", pk=sr.pk)


_FACILITY_MODEL_MAP = {
    "building": (Building, BuildingForm, "buildings"),
    "room": (Room, RoomForm, "rooms"),
    "category": (MaintenanceCategory, CategoryForm, "categories"),
}


@admin_portal_required
def facilities_manage(request):
    """Manage campus buildings, rooms, and maintenance categories."""
    building_form = BuildingForm()
    room_form = RoomForm()
    category_form = CategoryForm()
    active_tab = request.GET.get("tab", "buildings")

    if request.method == "POST":
        form_type = request.POST.get("form_type", "")
        if form_type == "building":
            active_tab = "buildings"
            building_form = BuildingForm(request.POST)
            if building_form.is_valid():
                bldg = building_form.save()
                messages.success(request, f"Building '{bldg.code}' added.")
                return redirect("/portal/facilities/?tab=buildings")
        elif form_type == "room":
            active_tab = "rooms"
            room_form = RoomForm(request.POST)
            if room_form.is_valid():
                room = room_form.save()
                if not room.is_active:
                    messages.info(
                        request,
                        f"Room '{room}' added as inactive because building '{room.building.code}' is inactive.",
                    )
                else:
                    messages.success(request, f"Room '{room}' added.")
                return redirect("/portal/facilities/?tab=rooms")
        elif form_type == "category":
            active_tab = "categories"
            category_form = CategoryForm(request.POST)
            if category_form.is_valid():
                cat = category_form.save()
                messages.success(request, f"Category '{cat.name}' added.")
                return redirect("/portal/facilities/?tab=categories")

    # Keep rooms synchronized if a building was previously deactivated
    Room.objects.filter(building__is_active=False, is_active=True).update(is_active=False)

    buildings = Building.objects.annotate(room_count=Count("rooms")).order_by("code")
    rooms = Room.objects.select_related("building").order_by("building__code", "room_number")
    categories = MaintenanceCategory.objects.annotate(
        request_count=Count("service_requests")
    ).order_by("name")

    return render(
        request,
        "web_portal/facilities.html",
        {
            "active_nav": "facilities",
            "active_tab": active_tab,
            "building_form": building_form,
            "room_form": room_form,
            "category_form": category_form,
            "buildings": buildings,
            "rooms": rooms,
            "categories": categories,
            "room_type_choices": Room.RoomType.choices,
        },
    )


@admin_portal_required
@require_POST
def edit_facility(request, kind: str, pk: int):
    """Updates an existing Building, Room, or MaintenanceCategory."""
    if kind not in _FACILITY_MODEL_MAP:
        messages.error(request, "Unknown facility type.")
        return redirect("portal-facilities")

    model_cls, form_cls, tab = _FACILITY_MODEL_MAP[kind]
    obj = get_object_or_404(model_cls, pk=pk)
    form = form_cls(request.POST, instance=obj)
    if form.is_valid():
        updated = form.save()
        if kind == "room" and not updated.building.is_active:
            messages.info(
                request,
                f"{updated} updated (remains inactive while building '{updated.building.code}' is inactive).",
            )
        else:
            messages.success(request, f"{updated} updated.")
    else:
        for errs in form.errors.values():
            for err in errs:
                messages.error(request, err)
    return redirect(f"/portal/facilities/?tab={tab}")


@admin_portal_required
@require_POST
def toggle_facility_active(request, kind: str, pk: int):
    """Activates or deactivates a Building, Room, or MaintenanceCategory."""
    if kind not in _FACILITY_MODEL_MAP:
        messages.error(request, "Unknown facility type.")
        return redirect("portal-facilities")

    model_cls, _, tab = _FACILITY_MODEL_MAP[kind]
    obj = get_object_or_404(model_cls, pk=pk)

    if kind == "room" and not obj.is_active and not obj.building.is_active:
        messages.error(
            request,
            f"Cannot activate '{obj}' while building '{obj.building.code}' is inactive. Activate the building first.",
        )
        return redirect(f"/portal/facilities/?tab={tab}")

    obj.is_active = not obj.is_active
    obj.save(update_fields=["is_active"])
    state = "activated" if obj.is_active else "deactivated"

    if kind == "building":
        room_count = obj.rooms.count()
        if room_count:
            messages.success(request, f"{obj} {state} ({room_count} room(s) also {state}).")
        else:
            messages.success(request, f"{obj} {state}.")
    else:
        messages.success(request, f"{obj} {state}.")
    return redirect(f"/portal/facilities/?tab={tab}")


@admin_portal_required
def reports_view(request):
    """Workload, unresolved cases, and turnaround time reports."""
    summary = build_report_summary_data()
    unresolved_requests = (
        ServiceRequest.objects.select_related(
            "room", "room__building", "category", "requester", "assigned_technician"
        )
        .exclude(status__in=[ServiceRequest.Status.COMPLETED, ServiceRequest.Status.CLOSED])
        .order_by("created_at")
    )
    completed_requests = (
        ServiceRequest.objects.select_related(
            "room", "room__building", "category", "requester", "assigned_technician"
        )
        .filter(status__in=[ServiceRequest.Status.COMPLETED, ServiceRequest.Status.CLOSED])
        .order_by("-completed_at", "-updated_at")[:25]
    )
    return render(
        request,
        "web_portal/reports.html",
        {
            "active_nav": "reports",
            "summary": summary,
            "unresolved_requests": unresolved_requests,
            "completed_requests": completed_requests,
        },
    )


@admin_portal_required
def reports_export_csv(request):
    """Exports all service requests and turnaround hours as a downloadable CSV."""
    response = HttpResponse(content_type="text/csv")
    response["Content-Disposition"] = 'attachment; filename="campus_maintenance_report.csv"'

    writer = csv.writer(response)
    writer.writerow(
        [
            "Ticket Number",
            "Title",
            "Building",
            "Room",
            "Category",
            "Priority",
            "Status",
            "Requester",
            "Assigned Technician",
            "Created At",
            "Completed At",
            "Turnaround Hours",
        ]
    )

    qs = ServiceRequest.objects.select_related(
        "room", "room__building", "category", "requester", "assigned_technician"
    ).order_by("-created_at")

    for sr in qs:
        writer.writerow(
            [
                sr.ticket_number,
                sr.title,
                sr.room.building.code,
                sr.room.room_number,
                sr.category.name,
                sr.get_priority_display(),
                sr.get_status_display(),
                sr.requester.full_name,
                sr.assigned_technician.full_name if sr.assigned_technician else "Unassigned",
                sr.created_at.strftime("%Y-%m-%d %H:%M"),
                sr.completed_at.strftime("%Y-%m-%d %H:%M") if sr.completed_at else "",
                sr.turnaround_hours if sr.turnaround_hours is not None else "",
            ]
        )

    return response


@admin_portal_required
def notifications_view(request):
    """Displays the administrator's in-app notifications."""
    qs = Notification.objects.select_related("service_request").filter(
        recipient=request.user
    )
    paginator = Paginator(qs, 20)
    page_obj = paginator.get_page(request.GET.get("page"))
    return render(
        request,
        "web_portal/notifications.html",
        {
            "active_nav": "notifications",
            "page_obj": page_obj,
        },
    )


@admin_portal_required
@require_POST
def notification_mark_read(request, pk: int):
    notification = get_object_or_404(Notification, pk=pk, recipient=request.user)
    if not notification.is_read:
        notification.is_read = True
        notification.save(update_fields=["is_read"])
    return redirect("portal-notifications")


@admin_portal_required
@require_POST
def notifications_mark_all_read(request):
    updated = Notification.objects.filter(
        recipient=request.user, is_read=False
    ).update(is_read=True)
    if updated:
        messages.success(request, f"Marked {updated} notification(s) as read.")
    else:
        messages.info(request, "All notifications are already read.")
    return redirect("portal-notifications")


@admin_portal_required
def profile_settings(request):
    """Allows Maintenance Administrators to update profile details, avatar, and password."""
    profile_form = ProfileUpdateForm(instance=request.user)
    password_form = PortalPasswordChangeForm(user=request.user)

    if request.method == "POST":
        form_type = request.POST.get("form_type", "")
        if form_type == "profile":
            profile_form = ProfileUpdateForm(request.POST, request.FILES, instance=request.user)
            if profile_form.is_valid():
                profile_form.save()
                messages.success(request, "Profile updated.")
                return redirect("portal-profile")
        elif form_type == "password":
            password_form = PortalPasswordChangeForm(user=request.user, data=request.POST)
            if password_form.is_valid():
                user = password_form.save()
                update_session_auth_hash(request, user)
                messages.success(request, "Password updated successfully.")
                return redirect("portal-profile")

    return render(
        request,
        "web_portal/profile.html",
        {
            "active_nav": "profile",
            "profile_form": profile_form,
            "password_form": password_form,
        },
    )


@admin_portal_required
@require_POST
def profile_remove_avatar(request):
    """Clears the current administrator's profile picture."""
    if request.user.avatar:
        request.user.avatar.delete(save=True)
        messages.success(request, "Profile picture removed.")
    else:
        messages.info(request, "No profile picture to remove.")
    return redirect("portal-profile")
