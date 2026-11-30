from django.db import models


class Building(models.Model):
    """Represents a campus building where maintenance issues can be reported."""

    code = models.CharField(max_length=20, unique=True, db_index=True)
    name = models.CharField(max_length=120)
    description = models.TextField(blank=True)
    is_active = models.BooleanField(default=True)
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ["code"]

    def __str__(self) -> str:
        return f"{self.code} - {self.name}"


class Room(models.Model):
    """Represents a specific room, lab, office, or common area inside a building."""

    class RoomType(models.TextChoices):
        CLASSROOM = "CLASSROOM", "Classroom"
        LABORATORY = "LABORATORY", "Laboratory"
        OFFICE = "OFFICE", "Office"
        RESTROOM = "RESTROOM", "Restroom"
        COMMON_AREA = "COMMON_AREA", "Common Area"

    building = models.ForeignKey(
        Building, on_delete=models.CASCADE, related_name="rooms"
    )
    room_number = models.CharField(max_length=30)
    floor = models.CharField(max_length=30, blank=True)
    room_type = models.CharField(
        max_length=20,
        choices=RoomType.choices,
        default=RoomType.CLASSROOM,
    )
    is_active = models.BooleanField(default=True)

    class Meta:
        ordering = ["building__code", "room_number"]
        constraints = [
            models.UniqueConstraint(
                fields=["building", "room_number"],
                name="unique_room_per_building",
            )
        ]

    def __str__(self) -> str:
        return f"{self.building.code} {self.room_number}"


class MaintenanceCategory(models.Model):
    """Classifies maintenance requests (e.g., Electrical, Plumbing, IT Equipment)."""

    name = models.CharField(max_length=80, unique=True)
    description = models.TextField(blank=True)
    is_active = models.BooleanField(default=True)

    class Meta:
        ordering = ["name"]
        verbose_name_plural = "Maintenance categories"

    def __str__(self) -> str:
        return self.name
