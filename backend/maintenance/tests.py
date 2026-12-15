import io
import shutil
import tempfile

from django.contrib.auth import get_user_model
from django.core.files.uploadedfile import SimpleUploadedFile
from django.test import override_settings
from django.urls import reverse
from PIL import Image
from rest_framework import status
from rest_framework.test import APITestCase

from facilities.models import Building, MaintenanceCategory, Room

from .models import (
    Notification,
    RequestAttachment,
    ServiceRequest,
    StatusHistory,
    StoredMediaFile,
)
from .storage import DatabaseMediaStorage

User = get_user_model()
TEMP_MEDIA_ROOT = tempfile.mkdtemp(prefix="campus_maint_test_media_")


def make_test_image(filename="evidence.png", color=(40, 120, 220)):
    buffer = io.BytesIO()
    img = Image.new("RGB", (64, 64), color=color)
    img.save(buffer, format="PNG")
    buffer.seek(0)
    return SimpleUploadedFile(filename, buffer.read(), content_type="image/png")


@override_settings(MEDIA_ROOT=TEMP_MEDIA_ROOT)
class MaintenanceWorkflowAPITests(APITestCase):
    @classmethod
    def tearDownClass(cls):
        super().tearDownClass()
        shutil.rmtree(TEMP_MEDIA_ROOT, ignore_errors=True)

    def setUp(self):
        self.admin = User.objects.create_user(
            username="admin_m",
            password="Password123!",
            role=User.Role.ADMIN,
            first_name="Admin",
            last_name="One",
        )
        self.tech1 = User.objects.create_user(
            username="tech_m1",
            password="Password123!",
            role=User.Role.TECHNICIAN,
            first_name="Tech",
            last_name="One",
        )
        self.tech2 = User.objects.create_user(
            username="tech_m2",
            password="Password123!",
            role=User.Role.TECHNICIAN,
            first_name="Tech",
            last_name="Two",
        )
        self.requester1 = User.objects.create_user(
            username="req_m1",
            password="Password123!",
            role=User.Role.REQUESTER,
            first_name="Student",
            last_name="One",
        )
        self.requester2 = User.objects.create_user(
            username="req_m2",
            password="Password123!",
            role=User.Role.REQUESTER,
            first_name="Student",
            last_name="Two",
        )

        self.bldg = Building.objects.create(code="ENGG", name="Engineering Building")
        self.room = Room.objects.create(
            building=self.bldg,
            room_number="204",
            floor="2nd Floor",
            room_type=Room.RoomType.LABORATORY,
        )
        self.category = MaintenanceCategory.objects.create(name="Electrical")

    def _create_sample_request(self, user=None):
        self.client.force_authenticate(user=user or self.requester1)
        res = self.client.post(
            reverse("service-request-list"),
            {
                "room": self.room.id,
                "category": self.category.id,
                "title": "Broken power outlet",
                "description": "Wall outlet near row 3 has no power.",
                "priority": ServiceRequest.Priority.HIGH,
            },
        )
        self.assertEqual(res.status_code, status.HTTP_201_CREATED)
        return res.data

    def test_create_request_sets_ticket_number_history_and_notifies_admin(self):
        data = self._create_sample_request()
        self.assertTrue(data["ticket_number"].startswith("REQ-"))
        self.assertEqual(data["status"], ServiceRequest.Status.SUBMITTED)
        self.assertEqual(len(data["status_history"]), 1)
        self.assertEqual(
            Notification.objects.filter(recipient=self.admin).count(), 1
        )

    def test_requester_edit_only_allowed_while_submitted_and_scoped_to_owner(self):
        created = self._create_sample_request(self.requester1)
        list_url = reverse("service-request-list")
        detail_url = reverse("service-request-detail", args=[created["id"]])
        attachments_url = reverse("service-request-attachments", args=[created["id"]])
        transition_url = reverse("service-request-transition", args=[created["id"]])

        # Owner can edit while SUBMITTED
        patch_ok = self.client.patch(detail_url, {"title": "Updated broken outlet"})
        self.assertEqual(patch_ok.status_code, status.HTTP_200_OK)
        self.assertEqual(patch_ok.data["title"], "Updated broken outlet")

        # Another requester sees 0 items in default ("mine") list, but sees it in ?scope=campus
        self.client.force_authenticate(user=self.requester2)
        own_list = self.client.get(list_url)
        self.assertEqual(own_list.status_code, status.HTTP_200_OK)
        self.assertEqual(own_list.data["count"], 0)

        campus_list = self.client.get(list_url, {"scope": "campus"})
        self.assertEqual(campus_list.status_code, status.HTTP_200_OK)
        self.assertEqual(campus_list.data["count"], 1)
        first_item = campus_list.data["results"][0]
        self.assertEqual(first_item["requester_name"], "Student One")
        self.assertEqual(first_item["requester_initials"], "SO")
        self.assertIsNone(first_item["requester_avatar"])

        # Another requester can view details (read-only), but CANNOT edit, upload, or transition
        other_get = self.client.get(detail_url)
        self.assertEqual(other_get.status_code, status.HTTP_200_OK)

        other_patch = self.client.patch(detail_url, {"title": "Hijacked title"})
        self.assertEqual(other_patch.status_code, status.HTTP_403_FORBIDDEN)

        other_upload = self.client.post(
            attachments_url,
            {
                "attachment_type": RequestAttachment.AttachmentType.BEFORE,
                "image": make_test_image("unauthorized.png"),
            },
            format="multipart",
        )
        self.assertEqual(other_upload.status_code, status.HTTP_403_FORBIDDEN)

        other_transition = self.client.post(
            transition_url,
            {"to_status": ServiceRequest.Status.CLOSED},
        )
        self.assertEqual(other_transition.status_code, status.HTTP_403_FORBIDDEN)

        # Unassigned technician still cannot access unassigned requests even with ?scope=campus
        self.client.force_authenticate(user=self.tech2)
        tech_campus = self.client.get(list_url, {"scope": "campus"})
        self.assertEqual(tech_campus.status_code, status.HTTP_200_OK)
        self.assertEqual(tech_campus.data["count"], 0)

        # Admin moves ticket to UNDER_REVIEW
        self.client.force_authenticate(user=self.admin)
        rev = self.client.post(
            transition_url,
            {"to_status": ServiceRequest.Status.UNDER_REVIEW},
        )
        self.assertEqual(rev.status_code, status.HTTP_200_OK)

        # Owner can NO LONGER edit after UNDER_REVIEW
        self.client.force_authenticate(user=self.requester1)
        patch_blocked = self.client.patch(detail_url, {"title": "Late edit"})
        self.assertEqual(patch_blocked.status_code, status.HTTP_403_FORBIDDEN)

    def test_technician_cannot_create_request_or_assign(self):
        self.client.force_authenticate(user=self.tech1)
        res = self.client.post(
            reverse("service-request-list"),
            {
                "room": self.room.id,
                "category": self.category.id,
                "title": "Test",
                "description": "Test",
            },
        )
        self.assertEqual(res.status_code, status.HTTP_403_FORBIDDEN)

    def test_full_valid_lifecycle_and_invalid_transitions(self):
        created = self._create_sample_request(self.requester1)
        req_id = created["id"]
        transition_url = reverse("service-request-transition", args=[req_id])
        assign_url = reverse("service-request-assign", args=[req_id])
        attachments_url = reverse("service-request-attachments", args=[req_id])

        # 1. Requester uploads BEFORE photo
        before_res = self.client.post(
            attachments_url,
            {
                "attachment_type": RequestAttachment.AttachmentType.BEFORE,
                "image": make_test_image("before.png"),
                "caption": "Outlet before repair",
            },
            format="multipart",
        )
        self.assertEqual(before_res.status_code, status.HTTP_201_CREATED)

        # Invalid: requester cannot upload AFTER photo
        bad_after = self.client.post(
            attachments_url,
            {
                "attachment_type": RequestAttachment.AttachmentType.AFTER,
                "image": make_test_image("fake_after.png"),
            },
            format="multipart",
        )
        self.assertEqual(bad_after.status_code, status.HTTP_403_FORBIDDEN)

        # Invalid: Admin cannot jump SUBMITTED -> COMPLETED or assign before UNDER_REVIEW
        self.client.force_authenticate(user=self.admin)
        jump_bad = self.client.post(
            transition_url,
            {"to_status": ServiceRequest.Status.COMPLETED, "work_notes": "Skip"},
        )
        self.assertEqual(jump_bad.status_code, status.HTTP_400_BAD_REQUEST)

        early_assign = self.client.post(
            assign_url,
            {"technician_id": self.tech1.id, "priority": ServiceRequest.Priority.URGENT},
        )
        self.assertEqual(early_assign.status_code, status.HTTP_400_BAD_REQUEST)

        # 2. Admin moves SUBMITTED -> UNDER_REVIEW
        step2 = self.client.post(
            transition_url,
            {"to_status": ServiceRequest.Status.UNDER_REVIEW, "remarks": "Checked"},
        )
        self.assertEqual(step2.status_code, status.HTTP_200_OK)
        self.assertEqual(step2.data["status"], ServiceRequest.Status.UNDER_REVIEW)

        # 3. Admin assigns tech1 -> ASSIGNED
        step3 = self.client.post(
            assign_url,
            {
                "technician_id": self.tech1.id,
                "priority": ServiceRequest.Priority.URGENT,
                "remarks": "Handle urgently",
            },
        )
        self.assertEqual(step3.status_code, status.HTTP_200_OK)
        self.assertEqual(step3.data["status"], ServiceRequest.Status.ASSIGNED)
        self.assertEqual(step3.data["assigned_technician"], self.tech1.id)
        self.assertEqual(step3.data["priority"], ServiceRequest.Priority.URGENT)

        # Unassigned tech2 cannot see or touch the request
        self.client.force_authenticate(user=self.tech2)
        tech2_list = self.client.get(reverse("service-request-list"))
        self.assertEqual(tech2_list.data["count"], 0)
        tech2_detail = self.client.get(reverse("service-request-detail", args=[req_id]))
        self.assertEqual(tech2_detail.status_code, status.HTTP_404_NOT_FOUND)

        # 4. Assigned tech1 starts work -> IN_PROGRESS
        self.client.force_authenticate(user=self.tech1)
        step4 = self.client.post(
            transition_url,
            {"to_status": ServiceRequest.Status.IN_PROGRESS, "remarks": "On site"},
        )
        self.assertEqual(step4.status_code, status.HTTP_200_OK)
        self.assertEqual(step4.data["status"], ServiceRequest.Status.IN_PROGRESS)

        # Invalid: completing without work_notes is rejected
        no_notes = self.client.post(
            transition_url,
            {"to_status": ServiceRequest.Status.COMPLETED},
        )
        self.assertEqual(no_notes.status_code, status.HTTP_400_BAD_REQUEST)

        # Tech1 uploads AFTER completion photo
        after_res = self.client.post(
            attachments_url,
            {
                "attachment_type": RequestAttachment.AttachmentType.AFTER,
                "image": make_test_image("after.png", color=(40, 200, 80)),
                "caption": "Outlet replaced and tested",
            },
            format="multipart",
        )
        self.assertEqual(after_res.status_code, status.HTTP_201_CREATED)

        # 5. Tech1 marks COMPLETED with work_notes
        step5 = self.client.post(
            transition_url,
            {
                "to_status": ServiceRequest.Status.COMPLETED,
                "work_notes": "Replaced damaged duplex outlet and verified 220V output.",
            },
        )
        self.assertEqual(step5.status_code, status.HTTP_200_OK)
        self.assertEqual(step5.data["status"], ServiceRequest.Status.COMPLETED)
        self.assertIsNotNone(step5.data["completed_at"])

        # Tech1 cannot close the ticket
        tech_close = self.client.post(
            transition_url,
            {"to_status": ServiceRequest.Status.CLOSED},
        )
        self.assertEqual(tech_close.status_code, status.HTTP_403_FORBIDDEN)

        # 6. Requester acknowledges resolution -> CLOSED
        self.client.force_authenticate(user=self.requester1)
        step6 = self.client.post(
            transition_url,
            {"to_status": ServiceRequest.Status.CLOSED, "remarks": "Works great now!"},
        )
        self.assertEqual(step6.status_code, status.HTTP_200_OK)
        self.assertEqual(step6.data["status"], ServiceRequest.Status.CLOSED)
        self.assertIsNotNone(step6.data["closed_at"])
        self.assertIsNotNone(step6.data["turnaround_hours"])
        self.assertEqual(len(step6.data["attachments"]), 2)
        self.assertEqual(len(step6.data["status_history"]), 6)

    def test_invalid_non_image_attachment_rejected(self):
        created = self._create_sample_request(self.requester1)
        bad_file = SimpleUploadedFile("notes.txt", b"not an image", content_type="text/plain")
        res = self.client.post(
            reverse("service-request-attachments", args=[created["id"]]),
            {"attachment_type": "BEFORE", "image": bad_file},
            format="multipart",
        )
        self.assertEqual(res.status_code, status.HTTP_400_BAD_REQUEST)

    def test_notifications_and_reports_summary(self):
        created = self._create_sample_request(self.requester1)
        req_id = created["id"]

        # Admin sees unread notification and marks it read
        self.client.force_authenticate(user=self.admin)
        notifs = self.client.get(reverse("notification-list"), {"is_read": "false"})
        self.assertEqual(notifs.status_code, status.HTTP_200_OK)
        self.assertEqual(notifs.data["count"], 1)

        notif_id = notifs.data["results"][0]["id"]
        mark_res = self.client.post(reverse("notification-mark-read", args=[notif_id]))
        self.assertEqual(mark_res.status_code, status.HTTP_200_OK)
        self.assertTrue(mark_res.data["is_read"])

        # Advance ticket to ASSIGNED so workload appears in report
        self.client.post(
            reverse("service-request-transition", args=[req_id]),
            {"to_status": ServiceRequest.Status.UNDER_REVIEW},
        )
        self.client.post(
            reverse("service-request-assign", args=[req_id]),
            {"technician_id": self.tech1.id},
        )

        # Admin can view summary report
        report = self.client.get(reverse("reports-summary"))
        self.assertEqual(report.status_code, status.HTTP_200_OK)
        self.assertEqual(report.data["total_requests"], 1)
        self.assertEqual(report.data["assigned_count"], 1)
        self.assertEqual(report.data["unresolved_count"], 1)
        tech1_row = next(
            row for row in report.data["technician_workload"] if row["username"] == "tech_m1"
        )
        self.assertEqual(tech1_row["active_count"], 1)

        # Requester is forbidden from admin reports
        self.client.force_authenticate(user=self.requester1)
        req_report = self.client.get(reverse("reports-summary"))
        self.assertEqual(req_report.status_code, status.HTTP_403_FORBIDDEN)

    def test_database_media_storage_persists_and_serves_image(self):
        from config.urls import serve_db_media
        from django.http import Http404
        from django.test import RequestFactory

        storage = DatabaseMediaStorage()
        uploaded = make_test_image("db_check.png", color=(40, 120, 200))
        saved_name = storage.save("requests/2026/12/db_check.png", uploaded)

        self.assertTrue(storage.exists(saved_name))
        self.assertGreater(storage.size(saved_name), 0)
        self.assertEqual(storage.url(saved_name), f"/media/{saved_name}")
        self.assertTrue(StoredMediaFile.objects.filter(name=saved_name).exists())

        factory = RequestFactory()
        req = factory.get(f"/media/{saved_name}")
        res = serve_db_media(req, saved_name)
        self.assertEqual(res.status_code, 200)
        self.assertEqual(res["Content-Type"], "image/png")
        self.assertGreater(len(res.content), 0)

        with self.assertRaises(Http404):
            serve_db_media(factory.get("/media/missing.png"), "missing.png")

        storage.delete(saved_name)
        self.assertFalse(storage.exists(saved_name))

    def test_seed_demo_data_populates_photos_idempotently(self):
        from django.core.management import call_command

        ServiceRequest.objects.all().delete()
        call_command("seed_demo_data", verbosity=0)
        self.assertEqual(ServiceRequest.objects.count(), 7)
        self.assertEqual(RequestAttachment.objects.count(), 12)
        # Running a second time stays idempotent
        call_command("seed_demo_data", verbosity=0)
        self.assertEqual(ServiceRequest.objects.count(), 7)
