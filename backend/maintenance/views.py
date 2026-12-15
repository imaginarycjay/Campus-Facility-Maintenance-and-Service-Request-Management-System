from django.contrib.auth import get_user_model
from django.core.exceptions import PermissionDenied as DjangoPermissionDenied
from django.core.exceptions import ValidationError as DjangoValidationError
from django.db.models import Avg, Count, DurationField, ExpressionWrapper, F, Q
from drf_spectacular.utils import extend_schema, extend_schema_view
from rest_framework import mixins, status, viewsets
from rest_framework.decorators import action
from rest_framework.exceptions import PermissionDenied, ValidationError
from rest_framework.parsers import FormParser, MultiPartParser
from rest_framework.permissions import IsAuthenticated
from rest_framework.response import Response
from rest_framework.views import APIView

from accounts.permissions import IsMaintenanceAdmin

from .models import Notification, RequestAttachment, ServiceRequest
from .permissions import ServiceRequestPermission
from .serializers import (
    AssignTechnicianSerializer,
    NotificationSerializer,
    ReportSummarySerializer,
    RequestAttachmentSerializer,
    ServiceRequestCreateSerializer,
    ServiceRequestDetailSerializer,
    ServiceRequestListSerializer,
    ServiceRequestUpdateSerializer,
    StatusTransitionSerializer,
)
from .services import assign_service_request, transition_service_request

User = get_user_model()


@extend_schema_view(
    list=extend_schema(tags=["Maintenance Requests"], summary="List service requests (scoped by role)"),
    retrieve=extend_schema(tags=["Maintenance Requests"], summary="Retrieve service request with photos and audit history"),
    create=extend_schema(
        tags=["Maintenance Requests"],
        summary="Submit a new service request",
        request=ServiceRequestCreateSerializer,
        responses={201: ServiceRequestDetailSerializer},
    ),
    update=extend_schema(
        tags=["Maintenance Requests"],
        summary="Update an eligible pending request",
        request=ServiceRequestUpdateSerializer,
        responses={200: ServiceRequestDetailSerializer},
    ),
    partial_update=extend_schema(
        tags=["Maintenance Requests"],
        summary="Partially update an eligible pending request",
        request=ServiceRequestUpdateSerializer,
        responses={200: ServiceRequestDetailSerializer},
    ),
    destroy=extend_schema(tags=["Maintenance Requests"], summary="Delete service request (Admin only)"),
)
class ServiceRequestViewSet(viewsets.ModelViewSet):
    permission_classes = [ServiceRequestPermission]
    filterset_fields = [
        "status",
        "priority",
        "category",
        "room",
        "room__building",
        "assigned_technician",
    ]
    search_fields = [
        "ticket_number",
        "title",
        "description",
        "room__room_number",
        "room__building__code",
        "room__building__name",
    ]
    ordering_fields = ["created_at", "updated_at", "priority", "status"]

    def get_queryset(self):
        user = self.request.user
        base_qs = ServiceRequest.objects.select_related(
            "requester",
            "assigned_technician",
            "room",
            "room__building",
            "category",
        ).prefetch_related(
            "attachments__uploaded_by",
            "status_history__changed_by",
        )

        if not user.is_authenticated:
            return base_qs.none()
        if user.is_maintenance_admin:
            return base_qs
        if user.is_technician:
            return base_qs.filter(assigned_technician=user)
        if self.action == "list":
            scope = self.request.query_params.get("scope", "").strip().lower()
            if scope == "campus":
                return base_qs
            return base_qs.filter(requester=user)
        # Detail actions use base_qs so ServiceRequestPermission enforces read-only
        # campus viewing vs. strict 403 owner-only mutations.
        return base_qs

    def get_serializer_class(self):
        if self.action == "list":
            return ServiceRequestListSerializer
        if self.action == "create":
            return ServiceRequestCreateSerializer
        if self.action in {"update", "partial_update"}:
            return ServiceRequestUpdateSerializer
        if self.action == "assign":
            return AssignTechnicianSerializer
        if self.action == "transition":
            return StatusTransitionSerializer
        if self.action == "attachments":
            return RequestAttachmentSerializer
        return ServiceRequestDetailSerializer

    def create(self, request, *args, **kwargs):
        serializer = self.get_serializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        instance = serializer.save()
        detail = ServiceRequestDetailSerializer(instance, context={"request": request})
        return Response(detail.data, status=status.HTTP_201_CREATED)

    def update(self, request, *args, **kwargs):
        partial = kwargs.pop("partial", False)
        instance = self.get_object()
        serializer = self.get_serializer(instance, data=request.data, partial=partial)
        serializer.is_valid(raise_exception=True)
        instance = serializer.save()
        detail = ServiceRequestDetailSerializer(instance, context={"request": request})
        return Response(detail.data, status=status.HTTP_200_OK)

    @extend_schema(
        tags=["Maintenance Requests"],
        summary="Assign a technician and priority (Admin only)",
        request=AssignTechnicianSerializer,
        responses={200: ServiceRequestDetailSerializer},
    )
    @action(detail=True, methods=["post"])
    def assign(self, request, pk=None):
        service_request = self.get_object()
        serializer = AssignTechnicianSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        try:
            updated = assign_service_request(
                service_request=service_request,
                technician=serializer.validated_data["technician"],
                actor=request.user,
                priority=serializer.validated_data.get("priority"),
                remarks=serializer.validated_data.get("remarks", ""),
            )
        except DjangoPermissionDenied as exc:
            raise PermissionDenied(str(exc))
        except DjangoValidationError as exc:
            raise ValidationError({"detail": exc.messages[0] if exc.messages else str(exc)})

        refreshed = self.get_queryset().get(pk=updated.pk)
        detail = ServiceRequestDetailSerializer(refreshed, context={"request": request})
        return Response(detail.data, status=status.HTTP_200_OK)

    @extend_schema(
        tags=["Maintenance Requests"],
        summary="Advance request workflow status with audit history",
        request=StatusTransitionSerializer,
        responses={200: ServiceRequestDetailSerializer},
    )
    @action(detail=True, methods=["post"])
    def transition(self, request, pk=None):
        service_request = self.get_object()
        serializer = StatusTransitionSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        try:
            updated = transition_service_request(
                service_request=service_request,
                to_status=serializer.validated_data["to_status"],
                actor=request.user,
                remarks=serializer.validated_data.get("remarks", ""),
                work_notes=serializer.validated_data.get("work_notes"),
            )
        except DjangoPermissionDenied as exc:
            raise PermissionDenied(str(exc))
        except DjangoValidationError as exc:
            raise ValidationError({"detail": exc.messages[0] if exc.messages else str(exc)})

        refreshed = self.get_queryset().get(pk=updated.pk)
        detail = ServiceRequestDetailSerializer(refreshed, context={"request": request})
        return Response(detail.data, status=status.HTTP_200_OK)

    @extend_schema(
        tags=["Maintenance Requests"],
        summary="List or upload before/after photographic evidence",
        request=RequestAttachmentSerializer,
        responses={200: RequestAttachmentSerializer(many=True), 201: RequestAttachmentSerializer},
    )
    @action(
        detail=True,
        methods=["get", "post"],
        parser_classes=[MultiPartParser, FormParser],
    )
    def attachments(self, request, pk=None):
        service_request = self.get_object()

        if request.method == "GET":
            qs = service_request.attachments.select_related("uploaded_by").all()
            serializer = RequestAttachmentSerializer(
                qs, many=True, context={"request": request}
            )
            return Response(serializer.data, status=status.HTTP_200_OK)

        serializer = RequestAttachmentSerializer(
            data=request.data, context={"request": request}
        )
        serializer.is_valid(raise_exception=True)
        att_type = serializer.validated_data.get(
            "attachment_type", RequestAttachment.AttachmentType.BEFORE
        )

        # Enforce role rules on BEFORE vs AFTER evidence photos
        user = request.user
        if att_type == RequestAttachment.AttachmentType.BEFORE:
            if not (user.is_maintenance_admin or service_request.requester_id == user.id):
                raise PermissionDenied("Only the requester or an administrator can upload 'Before' photos.")
            if not user.is_maintenance_admin and service_request.status not in {
                ServiceRequest.Status.SUBMITTED,
                ServiceRequest.Status.UNDER_REVIEW,
            }:
                raise ValidationError(
                    {"detail": "'Before' photos can only be added while the request is Submitted or Under Review."}
                )
        elif att_type == RequestAttachment.AttachmentType.AFTER:
            is_assigned_tech = (
                user.is_technician
                and service_request.assigned_technician_id == user.id
            )
            if not (user.is_maintenance_admin or is_assigned_tech):
                raise PermissionDenied(
                    "Only the assigned technician or an administrator can upload 'After' completion photos."
                )
            if service_request.status not in {
                ServiceRequest.Status.IN_PROGRESS,
                ServiceRequest.Status.COMPLETED,
            }:
                raise ValidationError(
                    {"detail": "'After' photos can only be uploaded when the request is In Progress or Completed."}
                )

        attachment = serializer.save(
            service_request=service_request,
            uploaded_by=user,
        )
        return Response(
            RequestAttachmentSerializer(attachment, context={"request": request}).data,
            status=status.HTTP_201_CREATED,
        )


@extend_schema_view(
    list=extend_schema(tags=["Notifications"], summary="List current user's notifications"),
    retrieve=extend_schema(tags=["Notifications"], summary="Retrieve a notification"),
)
class NotificationViewSet(
    mixins.ListModelMixin,
    mixins.RetrieveModelMixin,
    viewsets.GenericViewSet,
):
    serializer_class = NotificationSerializer
    permission_classes = [IsAuthenticated]
    filterset_fields = ["is_read"]
    queryset = Notification.objects.none()

    def get_queryset(self):
        if getattr(self, "swagger_fake_view", False) or not self.request.user.is_authenticated:
            return Notification.objects.none()
        return Notification.objects.select_related("service_request").filter(
            recipient=self.request.user
        )

    @extend_schema(
        tags=["Notifications"],
        summary="Mark a single notification as read",
        request=None,
        responses={200: NotificationSerializer},
    )
    @action(detail=True, methods=["post"], url_path="read")
    def mark_read(self, request, pk=None):
        notification = self.get_object()
        if not notification.is_read:
            notification.is_read = True
            notification.save(update_fields=["is_read"])
        return Response(self.get_serializer(notification).data, status=status.HTTP_200_OK)

    @extend_schema(
        tags=["Notifications"],
        summary="Mark all current user's notifications as read",
        request=None,
        responses={200: {"type": "object", "properties": {"updated": {"type": "integer"}}}},
    )
    @action(detail=False, methods=["post"], url_path="read-all")
    def mark_all_read(self, request):
        updated = Notification.objects.filter(
            recipient=request.user, is_read=False
        ).update(is_read=True)
        return Response({"updated": updated}, status=status.HTTP_200_OK)


def build_report_summary_data() -> dict:
    """
    Shared aggregation helper used by both DRF /api/reports/summary/
    and Sprint 3's Django Web Portal dashboard/reports views.
    """
    qs = ServiceRequest.objects.all()

    counts = qs.aggregate(
        total=Count("id"),
        pending=Count(
            "id",
            filter=Q(
                status__in=[
                    ServiceRequest.Status.SUBMITTED,
                    ServiceRequest.Status.UNDER_REVIEW,
                ]
            ),
        ),
        assigned=Count("id", filter=Q(status=ServiceRequest.Status.ASSIGNED)),
        in_progress=Count("id", filter=Q(status=ServiceRequest.Status.IN_PROGRESS)),
        completed=Count("id", filter=Q(status=ServiceRequest.Status.COMPLETED)),
        closed=Count("id", filter=Q(status=ServiceRequest.Status.CLOSED)),
    )

    avg_duration = (
        qs.filter(completed_at__isnull=False)
        .annotate(
            duration=ExpressionWrapper(
                F("completed_at") - F("created_at"),
                output_field=DurationField(),
            )
        )
        .aggregate(avg_turnaround=Avg("duration"))["avg_turnaround"]
    )
    avg_hours = (
        round(avg_duration.total_seconds() / 3600.0, 2)
        if avg_duration is not None
        else None
    )

    by_category = [
        {"label": row["category__name"], "count": row["count"]}
        for row in qs.values("category__name")
        .annotate(count=Count("id"))
        .order_by("-count", "category__name")
    ]
    by_priority = [
        {"label": row["priority"], "count": row["count"]}
        for row in qs.values("priority")
        .annotate(count=Count("id"))
        .order_by("priority")
    ]
    by_building = [
        {"label": f"{row['room__building__code']} - {row['room__building__name']}", "count": row["count"]}
        for row in qs.values("room__building__code", "room__building__name")
        .annotate(count=Count("id"))
        .order_by("-count", "room__building__code")
    ]

    technicians = (
        User.objects.filter(role=User.Role.TECHNICIAN, is_active=True)
        .annotate(
            active_count=Count(
                "assigned_requests",
                filter=Q(
                    assigned_requests__status__in=[
                        ServiceRequest.Status.ASSIGNED,
                        ServiceRequest.Status.IN_PROGRESS,
                    ]
                ),
            ),
            completed_count=Count(
                "assigned_requests",
                filter=Q(
                    assigned_requests__status__in=[
                        ServiceRequest.Status.COMPLETED,
                        ServiceRequest.Status.CLOSED,
                    ]
                ),
            ),
        )
        .order_by("first_name", "last_name", "username")
    )
    technician_workload = [
        {
            "id": tech.id,
            "username": tech.username,
            "full_name": tech.full_name,
            "active_count": tech.active_count,
            "completed_count": tech.completed_count,
        }
        for tech in technicians
    ]

    unresolved = counts["pending"] + counts["assigned"] + counts["in_progress"]
    return {
        "total_requests": counts["total"],
        "pending_count": counts["pending"],
        "assigned_count": counts["assigned"],
        "in_progress_count": counts["in_progress"],
        "completed_count": counts["completed"],
        "closed_count": counts["closed"],
        "unresolved_count": unresolved,
        "average_turnaround_hours": avg_hours,
        "by_category": by_category,
        "by_priority": by_priority,
        "by_building": by_building,
        "technician_workload": technician_workload,
    }


class ReportSummaryView(APIView):
    """Administrative summary report on workload, unresolved cases, and turnaround time."""

    permission_classes = [IsMaintenanceAdmin]

    @extend_schema(
        tags=["Reports"],
        summary="Get administrative workload and turnaround summary (Admin only)",
        responses={200: ReportSummarySerializer},
    )
    def get(self, request):
        data = build_report_summary_data()
        return Response(ReportSummarySerializer(data).data, status=status.HTTP_200_OK)
