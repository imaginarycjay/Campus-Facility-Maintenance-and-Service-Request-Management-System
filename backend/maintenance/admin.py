from django.contrib import admin

from .models import Notification, RequestAttachment, ServiceRequest, StatusHistory


class RequestAttachmentInline(admin.TabularInline):
    model = RequestAttachment
    extra = 0
    readonly_fields = ("uploaded_by", "uploaded_at")


class StatusHistoryInline(admin.TabularInline):
    model = StatusHistory
    extra = 0
    readonly_fields = ("from_status", "to_status", "changed_by", "remarks", "changed_at")
    can_delete = False


@admin.register(ServiceRequest)
class ServiceRequestAdmin(admin.ModelAdmin):
    list_display = (
        "ticket_number",
        "title",
        "room",
        "category",
        "priority",
        "status",
        "requester",
        "assigned_technician",
        "created_at",
    )
    list_filter = ("status", "priority", "category", "room__building")
    search_fields = ("ticket_number", "title", "description", "requester__username")
    readonly_fields = ("ticket_number", "created_at", "updated_at", "assigned_at", "completed_at", "closed_at")
    inlines = [RequestAttachmentInline, StatusHistoryInline]


@admin.register(RequestAttachment)
class RequestAttachmentAdmin(admin.ModelAdmin):
    list_display = ("service_request", "attachment_type", "uploaded_by", "uploaded_at")
    list_filter = ("attachment_type",)


@admin.register(StatusHistory)
class StatusHistoryAdmin(admin.ModelAdmin):
    list_display = ("service_request", "from_status", "to_status", "changed_by", "changed_at")
    list_filter = ("to_status",)


@admin.register(Notification)
class NotificationAdmin(admin.ModelAdmin):
    list_display = ("recipient", "title", "service_request", "is_read", "created_at")
    list_filter = ("is_read",)
