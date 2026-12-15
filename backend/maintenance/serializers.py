from django.contrib.auth import get_user_model
from drf_spectacular.utils import extend_schema_field
from rest_framework import serializers

from .models import Notification, RequestAttachment, ServiceRequest, StatusHistory
from .services import ALLOWED_TRANSITIONS, create_service_request

User = get_user_model()

MAX_ATTACHMENT_SIZE_BYTES = 5 * 1024 * 1024  # 5 MB


class RequestAttachmentSerializer(serializers.ModelSerializer):
    attachment_type_display = serializers.CharField(
        source="get_attachment_type_display", read_only=True
    )
    uploaded_by_name = serializers.CharField(
        source="uploaded_by.full_name", read_only=True
    )

    class Meta:
        model = RequestAttachment
        fields = [
            "id",
            "attachment_type",
            "attachment_type_display",
            "image",
            "caption",
            "uploaded_by",
            "uploaded_by_name",
            "uploaded_at",
        ]
        read_only_fields = [
            "id",
            "attachment_type_display",
            "uploaded_by",
            "uploaded_by_name",
            "uploaded_at",
        ]

    def validate_image(self, image):
        if image.size > MAX_ATTACHMENT_SIZE_BYTES:
            raise serializers.ValidationError(
                "Image file size must not exceed 5 MB."
            )
        return image


class StatusHistorySerializer(serializers.ModelSerializer):
    from_status_display = serializers.CharField(
        source="get_from_status_display", read_only=True
    )
    to_status_display = serializers.CharField(
        source="get_to_status_display", read_only=True
    )
    changed_by_name = serializers.CharField(
        source="changed_by.full_name", read_only=True
    )

    class Meta:
        model = StatusHistory
        fields = [
            "id",
            "from_status",
            "from_status_display",
            "to_status",
            "to_status_display",
            "changed_by",
            "changed_by_name",
            "remarks",
            "changed_at",
        ]


class ServiceRequestListSerializer(serializers.ModelSerializer):
    status_display = serializers.CharField(source="get_status_display", read_only=True)
    priority_display = serializers.CharField(source="get_priority_display", read_only=True)
    room_label = serializers.SerializerMethodField()
    building_code = serializers.CharField(source="room.building.code", read_only=True)
    building_name = serializers.CharField(source="room.building.name", read_only=True)
    category_name = serializers.CharField(source="category.name", read_only=True)
    requester_name = serializers.CharField(source="requester.full_name", read_only=True)
    requester_initials = serializers.CharField(source="requester.initials", read_only=True)
    requester_avatar = serializers.SerializerMethodField()
    assigned_technician_name = serializers.SerializerMethodField()
    attachment_count = serializers.IntegerField(source="attachments.count", read_only=True)

    class Meta:
        model = ServiceRequest
        fields = [
            "id",
            "ticket_number",
            "title",
            "status",
            "status_display",
            "priority",
            "priority_display",
            "room",
            "room_label",
            "building_code",
            "building_name",
            "category",
            "category_name",
            "requester",
            "requester_name",
            "requester_initials",
            "requester_avatar",
            "assigned_technician",
            "assigned_technician_name",
            "attachment_count",
            "created_at",
            "updated_at",
        ]

    @extend_schema_field(serializers.CharField())
    def get_room_label(self, obj) -> str:
        return str(obj.room)

    @extend_schema_field(serializers.CharField(allow_null=True))
    def get_requester_avatar(self, obj):
        if not obj.requester.avatar:
            return None
        request = self.context.get("request")
        url = obj.requester.avatar.url
        return request.build_absolute_uri(url) if request else url

    @extend_schema_field(serializers.CharField(allow_null=True))
    def get_assigned_technician_name(self, obj):
        return obj.assigned_technician.full_name if obj.assigned_technician else None


class ServiceRequestDetailSerializer(ServiceRequestListSerializer):
    attachments = RequestAttachmentSerializer(many=True, read_only=True)
    status_history = StatusHistorySerializer(many=True, read_only=True)
    turnaround_hours = serializers.FloatField(read_only=True)
    allowed_next_statuses = serializers.SerializerMethodField()

    class Meta(ServiceRequestListSerializer.Meta):
        fields = ServiceRequestListSerializer.Meta.fields + [
            "description",
            "work_notes",
            "assigned_at",
            "completed_at",
            "closed_at",
            "turnaround_hours",
            "allowed_next_statuses",
            "attachments",
            "status_history",
        ]

    @extend_schema_field(serializers.ListField(child=serializers.CharField()))
    def get_allowed_next_statuses(self, obj) -> list[str]:
        return sorted(ALLOWED_TRANSITIONS.get(obj.status, set()))


class ServiceRequestCreateSerializer(serializers.ModelSerializer):
    class Meta:
        model = ServiceRequest
        fields = ["room", "category", "title", "description", "priority"]
        extra_kwargs = {
            "priority": {"required": False},
        }

    def validate_room(self, room):
        if not room.is_active or not room.building.is_active:
            raise serializers.ValidationError("Selected room or building is inactive.")
        return room

    def validate_category(self, category):
        if not category.is_active:
            raise serializers.ValidationError("Selected maintenance category is inactive.")
        return category

    def create(self, validated_data):
        request = self.context["request"]
        return create_service_request(
            requester=request.user,
            room=validated_data["room"],
            category=validated_data["category"],
            title=validated_data["title"],
            description=validated_data["description"],
            priority=validated_data.get("priority"),
        )


class ServiceRequestUpdateSerializer(serializers.ModelSerializer):
    class Meta:
        model = ServiceRequest
        fields = ["room", "category", "title", "description", "priority"]

    def validate(self, attrs):
        request = self.context["request"]
        if not request.user.is_maintenance_admin and "priority" in attrs:
            # Requesters may suggest initial priority on creation, while admin controls changes.
            if self.instance.status != ServiceRequest.Status.SUBMITTED:
                raise serializers.ValidationError(
                    {"priority": "Only administrators can change priority after submission."}
                )
        return attrs


class AssignTechnicianSerializer(serializers.Serializer):
    technician_id = serializers.PrimaryKeyRelatedField(
        queryset=User.objects.filter(role=User.Role.TECHNICIAN, is_active=True),
        source="technician",
    )
    priority = serializers.ChoiceField(
        choices=ServiceRequest.Priority.choices,
        required=False,
    )
    remarks = serializers.CharField(required=False, allow_blank=True, default="")


class StatusTransitionSerializer(serializers.Serializer):
    to_status = serializers.ChoiceField(choices=ServiceRequest.Status.choices)
    remarks = serializers.CharField(required=False, allow_blank=True, default="")
    work_notes = serializers.CharField(required=False, allow_blank=True, default=None)


class NotificationSerializer(serializers.ModelSerializer):
    ticket_number = serializers.SerializerMethodField()

    class Meta:
        model = Notification
        fields = [
            "id",
            "service_request",
            "ticket_number",
            "title",
            "message",
            "is_read",
            "created_at",
        ]
        read_only_fields = fields

    @extend_schema_field(serializers.CharField(allow_null=True))
    def get_ticket_number(self, obj):
        return obj.service_request.ticket_number if obj.service_request else None


class TechnicianWorkloadItemSerializer(serializers.Serializer):
    id = serializers.IntegerField()
    username = serializers.CharField()
    full_name = serializers.CharField()
    active_count = serializers.IntegerField()
    completed_count = serializers.IntegerField()


class CountBucketSerializer(serializers.Serializer):
    label = serializers.CharField()
    count = serializers.IntegerField()


class ReportSummarySerializer(serializers.Serializer):
    total_requests = serializers.IntegerField()
    pending_count = serializers.IntegerField()
    assigned_count = serializers.IntegerField()
    in_progress_count = serializers.IntegerField()
    completed_count = serializers.IntegerField()
    closed_count = serializers.IntegerField()
    unresolved_count = serializers.IntegerField()
    average_turnaround_hours = serializers.FloatField(allow_null=True)
    by_category = CountBucketSerializer(many=True)
    by_priority = CountBucketSerializer(many=True)
    by_building = CountBucketSerializer(many=True)
    technician_workload = TechnicianWorkloadItemSerializer(many=True)
