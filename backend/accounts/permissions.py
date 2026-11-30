from rest_framework.permissions import SAFE_METHODS, BasePermission


class IsMaintenanceAdmin(BasePermission):
    """Allows access only to Maintenance Administrators or superusers."""

    message = "Administrator privileges are required for this action."

    def has_permission(self, request, view) -> bool:
        return bool(
            request.user
            and request.user.is_authenticated
            and request.user.is_maintenance_admin
        )


class IsTechnician(BasePermission):
    """Allows access only to Technicians."""

    message = "Technician privileges are required for this action."

    def has_permission(self, request, view) -> bool:
        return bool(
            request.user
            and request.user.is_authenticated
            and request.user.is_technician
        )


class IsRequester(BasePermission):
    """Allows access only to Requesters."""

    message = "Requester privileges are required for this action."

    def has_permission(self, request, view) -> bool:
        return bool(
            request.user
            and request.user.is_authenticated
            and request.user.is_requester
        )


class IsAdminOrReadOnly(BasePermission):
    """
    Allows any authenticated user to read (GET/HEAD/OPTIONS),
    but restricts create/update/delete operations to Maintenance Administrators.
    """

    message = "Only Maintenance Administrators can modify facility records."

    def has_permission(self, request, view) -> bool:
        if not (request.user and request.user.is_authenticated):
            return False
        if request.method in SAFE_METHODS:
            return True
        return request.user.is_maintenance_admin
