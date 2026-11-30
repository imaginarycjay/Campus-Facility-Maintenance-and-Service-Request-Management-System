from django.contrib import admin

from .models import Building, MaintenanceCategory, Room


@admin.register(Building)
class BuildingAdmin(admin.ModelAdmin):
    list_display = ("code", "name", "is_active", "created_at")
    list_filter = ("is_active",)
    search_fields = ("code", "name")


@admin.register(Room)
class RoomAdmin(admin.ModelAdmin):
    list_display = ("building", "room_number", "floor", "room_type", "is_active")
    list_filter = ("building", "room_type", "is_active")
    search_fields = ("room_number", "building__code", "building__name")


@admin.register(MaintenanceCategory)
class MaintenanceCategoryAdmin(admin.ModelAdmin):
    list_display = ("name", "is_active")
    list_filter = ("is_active",)
    search_fields = ("name",)
