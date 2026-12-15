from rest_framework.permissions import SAFE_METHODS, BasePermission

from .models import ServiceRequest


class ServiceRequestPermission(BasePermission):
    """
    Role- and object-level permission rules for ServiceRequest endpoints:
    - Admins: full access to all requests.
    - Requesters: create requests, view own requests, edit own requests ONLY while SUBMITTED.
    - Technicians: view assigned requests; progress updates go through /transition/ and /attachments/.
    """

    message = "You do not have permission to perform this action on this service request."

    def has_permission(self, request, view) -> bool:
        user = request.user
        if not (user and user.is_authenticated):
            return False

        if view.action == "create":
            return user.is_requester or user.is_maintenance_admin

        if view.action == "destroy":
            return user.is_maintenance_admin

        if view.action == "assign":
            return user.is_maintenance_admin

        return True

    def has_object_permission(self, request, view, obj: ServiceRequest) -> bool:
        user = request.user
        if user.is_maintenance_admin:
            return True

        if view.action == "attachments":
            if request.method in SAFE_METHODS:
                return (
                    user.is_requester
                    or obj.assigned_technician_id == user.id
                )
            # Fine-grained BEFORE/AFTER upload checks happen inside the action.
            return (
                obj.requester_id == user.id
                or obj.assigned_technician_id == user.id
            )

        if view.action == "transition":
            # Fine-grained checks happen inside the action & service layer.
            return (
                obj.requester_id == user.id
                or obj.assigned_technician_id == user.id
            )

        if request.method in SAFE_METHODS:
            return (
                user.is_requester
                or obj.assigned_technician_id == user.id
            )

        if view.action in {"update", "partial_update"}:
            if obj.requester_id != user.id:
                self.message = "You can only edit your own service requests."
                return False
            if obj.status != ServiceRequest.Status.SUBMITTED:
                self.message = (
                    "Requests can only be edited while in 'Submitted' status."
                )
                return False
            return True

        return False
