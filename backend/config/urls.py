from django.conf import settings
from django.conf.urls.static import static
from django.contrib import admin
from django.db import connection
from django.http import Http404, HttpResponse
from django.urls import include, path, re_path
from django.views.generic import RedirectView
from drf_spectacular.utils import extend_schema
from drf_spectacular.views import SpectacularAPIView, SpectacularSwaggerView
from rest_framework.decorators import api_view, permission_classes
from rest_framework.permissions import AllowAny
from rest_framework.response import Response

from maintenance.models import StoredMediaFile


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

def serve_db_media(request, path: str):
    """Serve PostgreSQL-persisted media files under /media/ on cloud hosts."""
    normalized = path.replace("\\", "/").lstrip("/")
    media_file = StoredMediaFile.objects.filter(name=normalized).first()
    if media_file is None:
        raise Http404("Media file not found.")
    response = HttpResponse(bytes(media_file.content), content_type=media_file.content_type)
    response["Cache-Control"] = "public, max-age=86400"
    return response


if settings.USE_DB_MEDIA_STORAGE:
    urlpatterns += [
        re_path(r"^media/(?P<path>.+)$", serve_db_media, name="db-media"),
    ]
elif settings.DEBUG:
    urlpatterns += static(settings.MEDIA_URL, document_root=settings.MEDIA_ROOT)
