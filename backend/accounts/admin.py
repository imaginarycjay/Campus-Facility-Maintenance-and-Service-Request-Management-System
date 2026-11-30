from django.contrib import admin
from django.contrib.auth.admin import UserAdmin as BaseUserAdmin

from .models import User


@admin.register(User)
class UserAdmin(BaseUserAdmin):
    list_display = ("username", "full_name", "email", "role", "department", "is_active")
    list_filter = ("role", "is_active", "is_staff")
    search_fields = ("username", "first_name", "last_name", "email", "department")

    fieldsets = BaseUserAdmin.fieldsets + (
        ("Campus Maintenance Profile", {"fields": ("role", "department", "phone_number")}),
    )
    add_fieldsets = BaseUserAdmin.add_fieldsets + (
        ("Campus Maintenance Profile", {"fields": ("role", "department", "phone_number")}),
    )
