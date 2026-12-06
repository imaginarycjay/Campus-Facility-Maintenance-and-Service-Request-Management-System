from functools import wraps

from django.contrib.auth.views import redirect_to_login
from django.shortcuts import render


def admin_portal_required(view_func):
    """
    Ensures the user is authenticated AND has Maintenance Administrator privileges.
    - Anonymous users are redirected to /portal/login/.
    - Non-admin authenticated users receive HTTP 403 Forbidden.
    """

    @wraps(view_func)
    def _wrapped(request, *args, **kwargs):
        if not request.user.is_authenticated:
            return redirect_to_login(request.get_full_path(), login_url="portal-login")
        if not request.user.is_maintenance_admin:
            return render(request, "web_portal/403.html", status=403)
        return view_func(request, *args, **kwargs)

    return _wrapped
