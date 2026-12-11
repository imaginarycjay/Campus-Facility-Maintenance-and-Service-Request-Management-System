from django.urls import path

from . import views

urlpatterns = [
    path("login/", views.portal_login, name="portal-login"),
    path("logout/", views.portal_logout, name="portal-logout"),
    path("", views.dashboard, name="portal-dashboard"),
    path("requests/", views.request_list, name="portal-request-list"),
    path("requests/<int:pk>/", views.request_detail, name="portal-request-detail"),
    path("requests/<int:pk>/review/", views.request_review, name="portal-request-review"),
    path("requests/<int:pk>/assign/", views.request_assign, name="portal-request-assign"),
    path("requests/<int:pk>/transition/", views.request_transition, name="portal-request-transition"),
    path(
        "requests/<int:pk>/attachments/",
        views.request_upload_attachment,
        name="portal-request-attachment",
    ),
    path("facilities/", views.facilities_manage, name="portal-facilities"),
    path(
        "facilities/<str:kind>/<int:pk>/edit/",
        views.edit_facility,
        name="portal-facility-edit",
    ),
    path(
        "facilities/<str:kind>/<int:pk>/toggle/",
        views.toggle_facility_active,
        name="portal-facility-toggle",
    ),
    path("reports/", views.reports_view, name="portal-reports"),
    path("reports/export.csv", views.reports_export_csv, name="portal-reports-csv"),
    path("notifications/", views.notifications_view, name="portal-notifications"),
    path(
        "notifications/<int:pk>/read/",
        views.notification_mark_read,
        name="portal-notification-read",
    ),
    path(
        "notifications/read-all/",
        views.notifications_mark_all_read,
        name="portal-notifications-read-all",
    ),
    path("profile/", views.profile_settings, name="portal-profile"),
    path("profile/avatar/remove/", views.profile_remove_avatar, name="portal-profile-avatar-remove"),
]
