from django.conf import settings
from django.conf.urls.static import static
from django.contrib import admin
from django.db import connection
from django.urls import include, path
from django.views.generic import RedirectView
from drf_spectacular.utils import extend_schema
from drf_spectacular.views import SpectacularAPIView, SpectacularSwaggerView
from rest_framework.decorators import api_view, permission_classes
from rest_framework.permissions import AllowAny
from rest_framework.response import Response


@extend_schema(
    tags=["System"],
    summary="Health check",
    responses={200: {"type": "object", "properties": {"status": {"type": "string"}, "database": {"type": "string"}}}},
)
@api_view(["GET"])
@permission_classes([AllowAny])
def health_check(request):
    """Lightweight connectivity check used by mobile clients and demos."""
    with connection.cursor() as cursor:
        cursor.execute("SELECT 1;")
    return Response({"status": "ok", "database": "connected"})


urlpatterns = [
    path("", RedirectView.as_view(pattern_name="portal-dashboard", permanent=False), name="root-redirect"),
    path("admin/", admin.site.urls),
    path("portal/", include("web_portal.urls")),
    path("api/health/", health_check, name="api-health"),
    path("api/schema/", SpectacularAPIView.as_view(), name="api-schema"),
    path("api/docs/", SpectacularSwaggerView.as_view(url_name="api-schema"), name="api-docs"),
    path("api/auth/", include("accounts.urls")),
    path("api/facilities/", include("facilities.urls")),
    path("api/", include("maintenance.urls")),
]

if settings.DEBUG:
    urlpatterns += static(settings.MEDIA_URL, document_root=settings.MEDIA_ROOT)
