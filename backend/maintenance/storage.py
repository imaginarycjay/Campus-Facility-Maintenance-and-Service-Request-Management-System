import mimetypes

from django.conf import settings
from django.core.files.base import ContentFile
from django.core.files.storage import Storage
from django.utils.deconstruct import deconstructible


@deconstructible
class DatabaseMediaStorage(Storage):
    """
    Django Storage backend that persists uploaded media files in PostgreSQL
    via maintenance.models.StoredMediaFile so uploads survive ephemeral
    container restarts (such as Render Free Tier).
    """

    def _normalize_name(self, name: str) -> str:
        return name.replace("\\", "/").lstrip("/")

    def _open(self, name, mode="rb"):
        from .models import StoredMediaFile

        normalized = self._normalize_name(name)
        record = StoredMediaFile.objects.get(name=normalized)
        return ContentFile(bytes(record.content), name=normalized)

    def _save(self, name, content):
        from .models import StoredMediaFile

        normalized = self._normalize_name(name)
        if hasattr(content, "seek"):
            content.seek(0)
        raw_bytes = content.read()
        if isinstance(raw_bytes, str):
            raw_bytes = raw_bytes.encode("utf-8")

        guessed_type, _ = mimetypes.guess_type(normalized)
        content_type = (
            getattr(content, "content_type", None)
            or guessed_type
            or "application/octet-stream"
        )

        StoredMediaFile.objects.update_or_create(
            name=normalized,
            defaults={
                "content": raw_bytes,
                "content_type": content_type,
                "size": len(raw_bytes),
            },
        )
        return normalized

    def exists(self, name):
        from .models import StoredMediaFile

        return StoredMediaFile.objects.filter(
            name=self._normalize_name(name)
        ).exists()

    def delete(self, name):
        from .models import StoredMediaFile

        StoredMediaFile.objects.filter(
            name=self._normalize_name(name)
        ).delete()

    def size(self, name):
        from .models import StoredMediaFile

        return (
            StoredMediaFile.objects.values_list("size", flat=True)
            .get(name=self._normalize_name(name))
        )

    def url(self, name):
        base = (settings.MEDIA_URL or "/media/").rstrip("/")
        return f"{base}/{self._normalize_name(name)}"
