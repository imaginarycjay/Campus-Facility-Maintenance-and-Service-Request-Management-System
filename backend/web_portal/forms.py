from django import forms
from django.contrib.auth import get_user_model
from django.db.models import Count, Q

from facilities.models import Building, MaintenanceCategory, Room
from maintenance.models import RequestAttachment, ServiceRequest

User = get_user_model()

MAX_ATTACHMENT_SIZE_BYTES = 5 * 1024 * 1024


class PortalLoginForm(forms.Form):
    username = forms.CharField(
        max_length=150,
        widget=forms.TextInput(
            attrs={
                "class": "form-control cf-auth-input",
                "placeholder": "Enter admin username",
                "autocomplete": "username",
                "autofocus": True,
            }
        ),
    )
    password = forms.CharField(
        widget=forms.PasswordInput(
            attrs={
                "class": "form-control cf-auth-input cf-auth-input--password",
                "placeholder": "Enter password",
                "autocomplete": "current-password",
            }
        )
    )


class TechnicianChoiceField(forms.ModelChoiceField):
    """Displays each technician alongside their live active workload count."""

    def label_from_instance(self, obj):
        active = getattr(obj, "active_count", 0)
        suffix = "active job" if active == 1 else "active jobs"
        return f"{obj.full_name} ({active} {suffix})"


class AssignTechnicianForm(forms.Form):
    technician = TechnicianChoiceField(
        queryset=User.objects.none(),
        widget=forms.Select(attrs={"class": "form-select"}),
        empty_label="-- Select Technician --",
    )
    priority = forms.ChoiceField(
        choices=ServiceRequest.Priority.choices,
        widget=forms.Select(attrs={"class": "form-select"}),
    )
    remarks = forms.CharField(
        required=False,
        widget=forms.Textarea(
            attrs={
                "class": "form-control",
                "rows": 2,
                "placeholder": "Optional assignment instructions...",
            }
        ),
    )

    def __init__(self, *args, **kwargs):
        super().__init__(*args, **kwargs)
        self.fields["technician"].queryset = (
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
                )
            )
            .order_by("active_count", "first_name", "last_name")
        )


class AttachmentUploadForm(forms.ModelForm):
    class Meta:
        model = RequestAttachment
        fields = ["attachment_type", "image", "caption"]
        widgets = {
            "attachment_type": forms.Select(attrs={"class": "form-select form-select-sm"}),
            "image": forms.ClearableFileInput(
                attrs={"class": "form-control form-control-sm", "accept": "image/*"}
            ),
            "caption": forms.TextInput(
                attrs={
                    "class": "form-control form-control-sm",
                    "placeholder": "Short caption (optional)",
                }
            ),
        }

    def clean_image(self):
        image = self.cleaned_data.get("image")
        if image and image.size > MAX_ATTACHMENT_SIZE_BYTES:
            raise forms.ValidationError("Image file size must not exceed 5 MB.")
        return image


class BuildingForm(forms.ModelForm):
    class Meta:
        model = Building
        fields = ["code", "name", "description"]
        widgets = {
            "code": forms.TextInput(attrs={"class": "form-control", "placeholder": "e.g., LIB"}),
            "name": forms.TextInput(attrs={"class": "form-control", "placeholder": "e.g., Campus Library"}),
            "description": forms.Textarea(attrs={"class": "form-control", "rows": 2}),
        }


class RoomForm(forms.ModelForm):
    class Meta:
        model = Room
        fields = ["building", "room_number", "floor", "room_type"]
        widgets = {
            "building": forms.Select(attrs={"class": "form-select"}),
            "room_number": forms.TextInput(attrs={"class": "form-control", "placeholder": "e.g., 203"}),
            "floor": forms.TextInput(attrs={"class": "form-control", "placeholder": "e.g., 2nd Floor"}),
            "room_type": forms.Select(attrs={"class": "form-select"}),
        }


class CategoryForm(forms.ModelForm):
    class Meta:
        model = MaintenanceCategory
        fields = ["name", "description"]
        widgets = {
            "name": forms.TextInput(attrs={"class": "form-control", "placeholder": "e.g., Carpentry"}),
            "description": forms.Textarea(attrs={"class": "form-control", "rows": 2}),
        }
