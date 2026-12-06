from maintenance.models import Notification


def portal_unread_notifications(request):
    """Exposes the unread notification count for authenticated maintenance admins."""
    if request.user.is_authenticated and request.user.is_maintenance_admin:
        count = Notification.objects.filter(
            recipient=request.user, is_read=False
        ).count()
    else:
        count = 0
    return {"unread_notifications_count": count}
