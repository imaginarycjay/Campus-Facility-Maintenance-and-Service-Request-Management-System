from django.conf import settings
from django.db import models
from django.utils import timezone


class ServiceRequest(models.Model):
    """
    Core maintenance ticket submitted by a campus requester, reviewed and
    assigned by an administrator, worked on by a technician, and closed
    once resolved.
    """

    class Status(models.TextChoices):
        SUBMITTED = "SUBMITTED", "Submitted"
        UNDER_REVIEW = "UNDER_REVIEW", "Under Review"
        ASSIGNED = "ASSIGNED", "Assigned"
        IN_PROGRESS = "IN_PROGRESS", "In Progress"
        COMPLETED = "COMPLETED", "Completed"
        CLOSED = "CLOSED", "Closed"

    class Priority(models.TextChoices):
        LOW = "LOW", "Low"
        MEDIUM = "MEDIUM", "Medium"
        HIGH = "HIGH", "High"
        URGENT = "URGENT", "Urgent"

    ticket_number = models.CharField(
        max_length=30, unique=True, blank=True, db_index=True
    )
    requester = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.PROTECT,
        related_name="submitted_requests",
    )
    assigned_technician = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.SET_NULL,
        null=True,
        blank=True,
        related_name="assigned_requests",
    )
    room = models.ForeignKey(
        "facilities.Room",
        on_delete=models.PROTECT,
        related_name="service_requests",
    )
    category = models.ForeignKey(
        "facilities.MaintenanceCategory",
        on_delete=models.PROTECT,
        related_name="service_requests",
    )
    title = models.CharField(max_length=160)
    description = models.TextField()
    priority = models.CharField(
        max_length=15,
        choices=Priority.choices,
        default=Priority.MEDIUM,
        db_index=True,
    )
    status = models.CharField(
        max_length=20,
        choices=Status.choices,
        default=Status.SUBMITTED,
        db_index=True,
    )
    work_notes = models.TextField(blank=True)

    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)
    assigned_at = models.DateTimeField(null=True, blank=True)
    completed_at = models.DateTimeField(null=True, blank=True)
    closed_at = models.DateTimeField(null=True, blank=True)

    class Meta:
        ordering = ["-created_at", "-id"]

    def save(self, *args, **kwargs):
        is_new = self.pk is None
        super().save(*args, **kwargs)
        if is_new and not self.ticket_number:
            year = (self.created_at or timezone.now()).year
            self.ticket_number = f"REQ-{year}-{self.pk:04d}"
            super().save(update_fields=["ticket_number"])

    @property
    def turnaround_hours(self):
        """Elapsed hours between submission and completion (or closure)."""
        end_time = self.completed_at or self.closed_at
        if not end_time or not self.created_at:
            return None
        delta = end_time - self.created_at
        return round(delta.total_seconds() / 3600.0, 2)

    def __str__(self) -> str:
        return f"{self.ticket_number or 'NEW'} - {self.title} ({self.status})"


class RequestAttachment(models.Model):
    """Photographic evidence attached before and after maintenance work."""

    class AttachmentType(models.TextChoices):
        BEFORE = "BEFORE", "Before Maintenance"
        AFTER = "AFTER", "After Maintenance"

    service_request = models.ForeignKey(
        ServiceRequest,
        on_delete=models.CASCADE,
        related_name="attachments",
    )
    uploaded_by = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.PROTECT,
        related_name="uploaded_attachments",
    )
    image = models.ImageField(upload_to="requests/%Y/%m/")
    attachment_type = models.CharField(
        max_length=10,
        choices=AttachmentType.choices,
        default=AttachmentType.BEFORE,
    )
    caption = models.CharField(max_length=200, blank=True)
    uploaded_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ["uploaded_at", "id"]

    def __str__(self) -> str:
        return f"{self.service_request.ticket_number} [{self.attachment_type}]"


class StatusHistory(models.Model):
    """Immutable timestamped audit log of every status transition."""

    service_request = models.ForeignKey(
        ServiceRequest,
        on_delete=models.CASCADE,
        related_name="status_history",
    )
    from_status = models.CharField(
        max_length=20,
        choices=ServiceRequest.Status.choices,
        blank=True,
    )
    to_status = models.CharField(
        max_length=20,
        choices=ServiceRequest.Status.choices,
    )
    changed_by = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.PROTECT,
        related_name="status_changes",
    )
    remarks = models.TextField(blank=True)
    changed_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ["changed_at", "id"]
        verbose_name_plural = "Status histories"

    def __str__(self) -> str:
        origin = self.from_status or "NEW"
        return f"{self.service_request.ticket_number}: {origin} -> {self.to_status}"


class Notification(models.Model):
    """In-app notification for status updates and technician job assignments."""

    recipient = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name="notifications",
    )
    service_request = models.ForeignKey(
        ServiceRequest,
        on_delete=models.CASCADE,
        related_name="notifications",
        null=True,
        blank=True,
    )
    title = models.CharField(max_length=160)
    message = models.TextField()
    is_read = models.BooleanField(default=False, db_index=True)
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ["-created_at", "-id"]

    def __str__(self) -> str:
        state = "Read" if self.is_read else "Unread"
        return f"[{state}] {self.recipient.username}: {self.title}"


class StoredMediaFile(models.Model):
    """
    PostgreSQL-backed binary file storage for uploaded media on ephemeral
    containers (e.g., Render Free Tier). Keeps Before/After photos persistent
    across restarts and spin-downs without external storage accounts.
    """

    name = models.CharField(max_length=255, unique=True, db_index=True)
    content = models.BinaryField()
    content_type = models.CharField(
        max_length=100, default="application/octet-stream"
    )
    size = models.PositiveIntegerField()
    updated_at = models.DateTimeField(auto_now=True)

    class Meta:
        ordering = ["-updated_at"]

    def __str__(self) -> str:
        return f"{self.name} ({self.size} bytes)"


SERVICE_REQUEST_STATUS_CHOICES = ServiceRequest.Status.choices
