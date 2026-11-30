from django.urls import include, path
from rest_framework.routers import DefaultRouter

from .views import NotificationViewSet, ReportSummaryView, ServiceRequestViewSet

router = DefaultRouter()
router.register("requests", ServiceRequestViewSet, basename="service-request")
router.register("notifications", NotificationViewSet, basename="notification")

urlpatterns = [
    path("", include(router.urls)),
    path("reports/summary/", ReportSummaryView.as_view(), name="reports-summary"),
]
