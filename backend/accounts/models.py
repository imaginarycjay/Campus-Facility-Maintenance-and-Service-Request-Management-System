from django.contrib.auth.models import AbstractUser
from django.db import models


class User(AbstractUser):
    """
    Custom user model supporting the three campus maintenance roles:
    - REQUESTER: Students, faculty, and campus staff who report issues.
    - TECHNICIAN: Maintenance staff assigned to fix reported issues.
    - ADMIN: Maintenance administrators who review, assign, and report.
    """

    class Role(models.TextChoices):
        REQUESTER = "REQUESTER", "Requester"
        TECHNICIAN = "TECHNICIAN", "Technician"
        ADMIN = "ADMIN", "Maintenance Administrator"

    role = models.CharField(
        max_length=20,
        choices=Role.choices,
        default=Role.REQUESTER,
        db_index=True,
    )
    department = models.CharField(max_length=120, blank=True)
    phone_number = models.CharField(max_length=30, blank=True)
    avatar = models.ImageField(upload_to="avatars/%Y/%m/", blank=True, null=True)

    @property
    def is_maintenance_admin(self) -> bool:
        return self.is_superuser or self.role == self.Role.ADMIN

    @property
    def is_technician(self) -> bool:
        return self.role == self.Role.TECHNICIAN

    @property
    def is_requester(self) -> bool:
        return self.role == self.Role.REQUESTER

    @property
    def full_name(self) -> str:
        name = f"{self.first_name} {self.last_name}".strip()
        return name or self.username

    @property
    def initials(self) -> str:
        parts = [p[0].upper() for p in self.full_name.split() if p]
        if len(parts) >= 2:
            return f"{parts[0]}{parts[-1]}"
        return (self.username[:2] if self.username else "?").upper()

    def __str__(self) -> str:
        return f"{self.username} ({self.get_role_display()})"
