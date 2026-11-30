from rest_framework import serializers

from .models import Building, MaintenanceCategory, Room


class BuildingSerializer(serializers.ModelSerializer):
    room_count = serializers.IntegerField(source="rooms.count", read_only=True)

    class Meta:
        model = Building
        fields = ["id", "code", "name", "description", "is_active", "room_count", "created_at"]
        read_only_fields = ["id", "room_count", "created_at"]


class RoomSerializer(serializers.ModelSerializer):
    building_code = serializers.CharField(source="building.code", read_only=True)
    building_name = serializers.CharField(source="building.name", read_only=True)
    room_type_display = serializers.CharField(source="get_room_type_display", read_only=True)

    class Meta:
        model = Room
        fields = [
            "id",
            "building",
            "building_code",
            "building_name",
            "room_number",
            "floor",
            "room_type",
            "room_type_display",
            "is_active",
        ]
        read_only_fields = ["id", "building_code", "building_name", "room_type_display"]


class MaintenanceCategorySerializer(serializers.ModelSerializer):
    class Meta:
        model = MaintenanceCategory
        fields = ["id", "name", "description", "is_active"]
        read_only_fields = ["id"]
