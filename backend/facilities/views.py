from drf_spectacular.utils import extend_schema, extend_schema_view
from rest_framework import viewsets

from accounts.permissions import IsAdminOrReadOnly

from .models import Building, MaintenanceCategory, Room
from .serializers import (
    BuildingSerializer,
    MaintenanceCategorySerializer,
    RoomSerializer,
)


@extend_schema_view(
    list=extend_schema(tags=["Facilities"], summary="List campus buildings"),
    retrieve=extend_schema(tags=["Facilities"], summary="Retrieve building details"),
    create=extend_schema(tags=["Facilities"], summary="Create building (Admin only)"),
    update=extend_schema(tags=["Facilities"], summary="Update building (Admin only)"),
    partial_update=extend_schema(tags=["Facilities"], summary="Partially update building (Admin only)"),
    destroy=extend_schema(tags=["Facilities"], summary="Delete building (Admin only)"),
)
class BuildingViewSet(viewsets.ModelViewSet):
    queryset = Building.objects.all()
    serializer_class = BuildingSerializer
    permission_classes = [IsAdminOrReadOnly]
    filterset_fields = ["is_active"]
    search_fields = ["code", "name"]
    ordering_fields = ["code", "name", "created_at"]


@extend_schema_view(
    list=extend_schema(tags=["Facilities"], summary="List rooms (filterable by building)"),
    retrieve=extend_schema(tags=["Facilities"], summary="Retrieve room details"),
    create=extend_schema(tags=["Facilities"], summary="Create room (Admin only)"),
    update=extend_schema(tags=["Facilities"], summary="Update room (Admin only)"),
    partial_update=extend_schema(tags=["Facilities"], summary="Partially update room (Admin only)"),
    destroy=extend_schema(tags=["Facilities"], summary="Delete room (Admin only)"),
)
class RoomViewSet(viewsets.ModelViewSet):
    queryset = Room.objects.select_related("building").all()
    serializer_class = RoomSerializer
    permission_classes = [IsAdminOrReadOnly]
    filterset_fields = ["building", "room_type", "is_active"]
    search_fields = ["room_number", "floor", "building__code", "building__name"]
    ordering_fields = ["building__code", "room_number"]


@extend_schema_view(
    list=extend_schema(tags=["Facilities"], summary="List maintenance categories"),
    retrieve=extend_schema(tags=["Facilities"], summary="Retrieve category details"),
    create=extend_schema(tags=["Facilities"], summary="Create category (Admin only)"),
    update=extend_schema(tags=["Facilities"], summary="Update category (Admin only)"),
    partial_update=extend_schema(tags=["Facilities"], summary="Partially update category (Admin only)"),
    destroy=extend_schema(tags=["Facilities"], summary="Delete category (Admin only)"),
)
class MaintenanceCategoryViewSet(viewsets.ModelViewSet):
    queryset = MaintenanceCategory.objects.all()
    serializer_class = MaintenanceCategorySerializer
    permission_classes = [IsAdminOrReadOnly]
    filterset_fields = ["is_active"]
    search_fields = ["name", "description"]
    ordering_fields = ["name"]
