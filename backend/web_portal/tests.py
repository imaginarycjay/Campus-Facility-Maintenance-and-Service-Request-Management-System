import io
import shutil
import tempfile

from django.contrib.auth import get_user_model
from django.core.files.uploadedfile import SimpleUploadedFile
from django.test import TestCase, override_settings
from django.urls import reverse
from PIL import Image

from facilities.models import Building, MaintenanceCategory, Room
from maintenance.models import Notification, RequestAttachment, ServiceRequest
from maintenance.services import create_service_request

User = get_user_model()
TEMP_MEDIA_ROOT = tempfile.mkdtemp(prefix="campus_maint_portal_media_")


def make_portal_test_image(filename="portal_evidence.png", color=(30, 144, 255)):
    buffer = io.BytesIO()
    img = Image.new("RGB", (64, 64), color=color)
    img.save(buffer, format="PNG")
    buffer.seek(0)
    return SimpleUploadedFile(filename, buffer.read(), content_type="image/png")


@override_settings(MEDIA_ROOT=TEMP_MEDIA_ROOT)
class WebPortalTests(TestCase):
    @classmethod
    def tearDownClass(cls):
        super().tearDownClass()
        shutil.rmtree(TEMP_MEDIA_ROOT, ignore_errors=True)

    def setUp(self):
        self.admin = User.objects.create_user(
            username="portal_admin",
            password="Password123!",
            role=User.Role.ADMIN,
            first_name="Maria",
            last_name="Santos",
        )
        self.tech = User.objects.create_user(
            username="portal_tech",
            password="Password123!",
            role=User.Role.TECHNICIAN,
            first_name="Juan",
            last_name="Dela Cruz",
        )
        self.requester = User.objects.create_user(
            username="portal_req",
            password="Password123!",
            role=User.Role.REQUESTER,
            first_name="Alex",
            last_name="Garcia",
        )

        self.bldg = Building.objects.create(code="ENGG", name="Engineering Building")
        self.room = Room.objects.create(
            building=self.bldg,
            room_number="205",
            floor="2nd Floor",
            room_type=Room.RoomType.CLASSROOM,
        )
        self.category = MaintenanceCategory.objects.create(name="Electrical")

        self.sr = create_service_request(
            requester=self.requester,
            room=self.room,
            category=self.category,
            title="Broken ceiling fan switch",
            description="Switch in front row sparks lightly when toggled.",
            priority=ServiceRequest.Priority.HIGH,
        )

    def test_root_and_anonymous_portal_redirects(self):
        root_res = self.client.get(reverse("root-redirect"))
        self.assertEqual(root_res.status_code, 302)
        self.assertIn("/portal/", root_res["Location"])

        dash_res = self.client.get(reverse("portal-dashboard"))
        self.assertEqual(dash_res.status_code, 302)
        self.assertIn("/portal/login/", dash_res["Location"])

        login_page = self.client.get(reverse("portal-login"))
        self.assertEqual(login_page.status_code, 200)
        self.assertContains(login_page, "cf-auth-card")
        self.assertContains(login_page, "cf-auth-split")
        self.assertContains(login_page, "cf-auth-aside")
        self.assertContains(login_page, "Central Intake")
        self.assertContains(login_page, "Diortho")
        self.assertContains(login_page, "diortho-favicon.svg")
        self.assertContains(login_page, "web_portal/css/portal.css")
        self.assertNotContains(login_page, "bi-tools")

    def test_non_admin_login_rejected_and_authenticated_non_admin_gets_403(self):
        for non_admin in (self.requester, self.tech):
            res = self.client.post(
                reverse("portal-login"),
                {"username": non_admin.username, "password": "Password123!"},
            )
            self.assertEqual(res.status_code, 200)
            self.assertContains(res, "restricted to Maintenance Administrators")

            self.client.force_login(non_admin)
            dash = self.client.get(reverse("portal-dashboard"))
            self.assertEqual(dash.status_code, 403)
            self.assertContains(dash, "cf-auth-card", status_code=403)
            self.assertContains(dash, "Diortho", status_code=403)
            self.client.logout()

    def test_admin_login_dashboard_and_request_filtering(self):
        login_res = self.client.post(
            reverse("portal-login"),
            {"username": "portal_admin", "password": "Password123!"},
        )
        self.assertRedirects(login_res, reverse("portal-dashboard"))

        dash = self.client.get(reverse("portal-dashboard"))
        self.assertEqual(dash.status_code, 200)
        self.assertContains(dash, self.sr.ticket_number)
        self.assertContains(dash, "Juan Dela Cruz")
        self.assertContains(dash, "web_portal/css/portal.css")
        self.assertContains(dash, "cf-mobile-offcanvas")
        self.assertContains(dash, 'aria-label="Ticket actions"')
        self.assertContains(dash, "Diortho")
        self.assertContains(dash, "Operational")
        self.assertContains(dash, "Resolution Monitoring")
        self.assertEqual(dash.context["resolution_rate_pct"], 0)
        self.assertEqual(dash.context["active_buildings_count"], 1)

        pending_dash = self.client.get(reverse("portal-dashboard"), {"queue": "pending"})
        self.assertEqual(pending_dash.status_code, 200)
        self.assertEqual(list(pending_dash.context["recent_unresolved"]), [self.sr])

        active_dash = self.client.get(reverse("portal-dashboard"), {"queue": "active"})
        self.assertEqual(active_dash.status_code, 200)
        self.assertEqual(list(active_dash.context["recent_unresolved"]), [])
        self.assertContains(active_dash, "No open service requests in this queue.")

        filtered = self.client.get(
            reverse("portal-request-list"),
            {"status": ServiceRequest.Status.SUBMITTED, "q": "ceiling fan"},
        )
        self.assertEqual(filtered.status_code, 200)
        self.assertContains(filtered, self.sr.ticket_number)

        empty_filter = self.client.get(
            reverse("portal-request-list"),
            {"status": ServiceRequest.Status.CLOSED},
        )
        self.assertEqual(empty_filter.status_code, 200)
        self.assertNotContains(empty_filter, self.sr.ticket_number)

    def test_end_to_end_web_portal_workflow_and_invalid_guards(self):
        self.client.force_login(self.admin)
        detail_url = reverse("portal-request-detail", args=[self.sr.pk])

        # Invalid: cannot assign before UNDER_REVIEW
        early_assign = self.client.post(
            reverse("portal-request-assign", args=[self.sr.pk]),
            {"technician": self.tech.pk, "priority": ServiceRequest.Priority.URGENT},
            follow=True,
        )
        self.assertEqual(early_assign.status_code, 200)
        self.sr.refresh_from_db()
        self.assertEqual(self.sr.status, ServiceRequest.Status.SUBMITTED)

        # 1. Review -> UNDER_REVIEW
        review_res = self.client.post(
            reverse("portal-request-review", args=[self.sr.pk]),
            {"remarks": "Verified with custodian."},
        )
        self.assertRedirects(review_res, detail_url)
        self.sr.refresh_from_db()
        self.assertEqual(self.sr.status, ServiceRequest.Status.UNDER_REVIEW)

        # 2. Assign -> ASSIGNED
        assign_res = self.client.post(
            reverse("portal-request-assign", args=[self.sr.pk]),
            {
                "technician": self.tech.pk,
                "priority": ServiceRequest.Priority.URGENT,
                "remarks": "Priority electrical safety fix.",
            },
        )
        self.assertRedirects(assign_res, detail_url)
        self.sr.refresh_from_db()
        self.assertEqual(self.sr.status, ServiceRequest.Status.ASSIGNED)
        self.assertEqual(self.sr.assigned_technician_id, self.tech.pk)
        self.assertEqual(self.sr.priority, ServiceRequest.Priority.URGENT)
        self.assertTrue(
            Notification.objects.filter(recipient=self.tech, service_request=self.sr).exists()
        )

        # 3. Transition -> IN_PROGRESS
        prog_res = self.client.post(
            reverse("portal-request-transition", args=[self.sr.pk]),
            {"to_status": ServiceRequest.Status.IN_PROGRESS},
        )
        self.assertRedirects(prog_res, detail_url)

        # Invalid: completing without work_notes keeps IN_PROGRESS
        bad_complete = self.client.post(
            reverse("portal-request-transition", args=[self.sr.pk]),
            {"to_status": ServiceRequest.Status.COMPLETED, "work_notes": ""},
            follow=True,
        )
        self.assertEqual(bad_complete.status_code, 200)
        self.sr.refresh_from_db()
        self.assertEqual(self.sr.status, ServiceRequest.Status.IN_PROGRESS)

        # 4. Upload photo via portal & complete with work_notes -> COMPLETED -> CLOSED
        upload_res = self.client.post(
            reverse("portal-request-attachment", args=[self.sr.pk]),
            {
                "attachment_type": RequestAttachment.AttachmentType.AFTER,
                "image": make_portal_test_image(),
                "caption": "Replaced rotary switch",
            },
        )
        self.assertRedirects(upload_res, detail_url)
        self.assertEqual(self.sr.attachments.count(), 1)

        comp_res = self.client.post(
            reverse("portal-request-transition", args=[self.sr.pk]),
            {
                "to_status": ServiceRequest.Status.COMPLETED,
                "work_notes": "Replaced burnt fan switch and verified operation.",
            },
        )
        self.assertRedirects(comp_res, detail_url)

        close_res = self.client.post(
            reverse("portal-request-transition", args=[self.sr.pk]),
            {"to_status": ServiceRequest.Status.CLOSED, "remarks": "Signed off."},
        )
        self.assertRedirects(close_res, detail_url)

        self.sr.refresh_from_db()
        self.assertEqual(self.sr.status, ServiceRequest.Status.CLOSED)
        self.assertEqual(self.sr.status_history.count(), 6)

    def test_facilities_management_reports_csv_and_notifications(self):
        self.client.force_login(self.admin)

        # Create Building, Room, Category and toggle active
        bldg_res = self.client.post(
            reverse("portal-facilities"),
            {"form_type": "building", "code": "LIB", "name": "Campus Library", "description": ""},
        )
        self.assertEqual(bldg_res.status_code, 302)
        lib = Building.objects.get(code="LIB")

        room_res = self.client.post(
            reverse("portal-facilities"),
            {
                "form_type": "room",
                "building": lib.pk,
                "room_number": "101",
                "floor": "1st Floor",
                "room_type": Room.RoomType.COMMON_AREA,
            },
        )
        self.assertEqual(room_res.status_code, 302)
        self.assertTrue(Room.objects.filter(building=lib, room_number="101").exists())

        cat_res = self.client.post(
            reverse("portal-facilities"),
            {"form_type": "category", "name": "Carpentry", "description": "Doors and cabinets"},
        )
        self.assertEqual(cat_res.status_code, 302)
        self.assertTrue(MaintenanceCategory.objects.filter(name="Carpentry").exists())

        toggle_res = self.client.post(reverse("portal-facility-toggle", args=["building", lib.pk]))
        self.assertEqual(toggle_res.status_code, 302)
        lib.refresh_from_db()
        lib_room = Room.objects.get(building=lib, room_number="101")
        self.assertFalse(lib.is_active)
        self.assertFalse(lib_room.is_active)

        # Cannot activate a room while its building is inactive
        blocked_room_toggle = self.client.post(
            reverse("portal-facility-toggle", args=["room", lib_room.pk]),
            follow=True,
        )
        self.assertContains(blocked_room_toggle, "Activate the building first")
        lib_room.refresh_from_db()
        self.assertFalse(lib_room.is_active)

        # Reactivating the building reactivates its rooms
        self.client.post(reverse("portal-facility-toggle", args=["building", lib.pk]))
        lib.refresh_from_db()
        lib_room.refresh_from_db()
        self.assertTrue(lib.is_active)
        self.assertTrue(lib_room.is_active)

        # Reports view & CSV export
        rep_res = self.client.get(reverse("portal-reports"))
        self.assertEqual(rep_res.status_code, 200)
        self.assertContains(rep_res, self.sr.ticket_number)

        csv_res = self.client.get(reverse("portal-reports-csv"))
        self.assertEqual(csv_res.status_code, 200)
        self.assertEqual(csv_res["Content-Type"], "text/csv")
        self.assertIn(self.sr.ticket_number, csv_res.content.decode("utf-8"))

        # Notifications list & mark-all-read
        notif_page = self.client.get(reverse("portal-notifications"))
        self.assertEqual(notif_page.status_code, 200)
        self.assertGreater(
            Notification.objects.filter(recipient=self.admin, is_read=False).count(), 0
        )
        self.assertNotContains(notif_page, 'aria-disabled="true"')

        mark_all = self.client.post(reverse("portal-notifications-read-all"))
        self.assertRedirects(mark_all, reverse("portal-notifications"))
        self.assertEqual(
            Notification.objects.filter(recipient=self.admin, is_read=False).count(), 0
        )

        # Once all notifications are read, the Mark All as Read button is disabled
        read_notif_page = self.client.get(reverse("portal-notifications"))
        self.assertEqual(read_notif_page.status_code, 200)
        self.assertContains(read_notif_page, 'disabled aria-disabled="true"')

        # Posting mark-all-read with 0 unread flashes an informative message
        second_mark_all = self.client.post(
            reverse("portal-notifications-read-all"), follow=True
        )
        self.assertContains(second_mark_all, "All notifications are already read.")

    def test_admin_can_edit_buildings_rooms_and_categories(self):
        # Non-admin blocked
        self.client.force_login(self.requester)
        denied = self.client.post(
            reverse("portal-facility-edit", args=["building", self.bldg.pk]),
            {"code": "HACK", "name": "Nope"},
        )
        self.assertEqual(denied.status_code, 403)
        self.client.logout()

        # Admin edits Building name, code, description
        self.client.force_login(self.admin)
        bldg_edit = self.client.post(
            reverse("portal-facility-edit", args=["building", self.bldg.pk]),
            {
                "code": "ENGG",
                "name": "Engineering & IT Complex",
                "description": "Main engineering labs",
            },
            follow=True,
        )
        self.assertEqual(bldg_edit.status_code, 200)
        self.bldg.refresh_from_db()
        self.assertEqual(self.bldg.name, "Engineering & IT Complex")
        self.assertContains(bldg_edit, "Engineering &amp; IT Complex")

        # Admin edits Room name/number, floor, and type
        room_edit = self.client.post(
            reverse("portal-facility-edit", args=["room", self.room.pk]),
            {
                "building": self.bldg.pk,
                "room_number": "Lab 205-A",
                "floor": "2nd Floor East",
                "room_type": Room.RoomType.LABORATORY,
            },
            follow=True,
        )
        self.assertEqual(room_edit.status_code, 200)
        self.room.refresh_from_db()
        self.assertEqual(self.room.room_number, "Lab 205-A")
        self.assertEqual(self.room.room_type, Room.RoomType.LABORATORY)

        # Duplicate room in same building is rejected cleanly
        other_room = Room.objects.create(
            building=self.bldg, room_number="206", floor="2nd Floor"
        )
        dup_res = self.client.post(
            reverse("portal-facility-edit", args=["room", other_room.pk]),
            {
                "building": self.bldg.pk,
                "room_number": "Lab 205-A",
                "floor": "2nd Floor",
                "room_type": Room.RoomType.CLASSROOM,
            },
            follow=True,
        )
        self.assertEqual(dup_res.status_code, 200)
        other_room.refresh_from_db()
        self.assertEqual(other_room.room_number, "206")
        self.assertContains(dup_res, "already exists")

        # Admin edits Category name
        cat_edit = self.client.post(
            reverse("portal-facility-edit", args=["category", self.category.pk]),
            {"name": "Electrical & Lighting", "description": "Breakers and bulbs"},
            follow=True,
        )
        self.assertEqual(cat_edit.status_code, 200)
        self.category.refresh_from_db()
        self.assertEqual(self.category.name, "Electrical & Lighting")

    def test_admin_profile_update_avatar_and_password_change(self):
        profile_url = reverse("portal-profile")
        remove_avatar_url = reverse("portal-profile-avatar-remove")

        # Non-admin blocked
        self.client.force_login(self.requester)
        self.assertEqual(self.client.get(profile_url).status_code, 403)
        self.client.logout()

        # Admin views profile page
        self.client.force_login(self.admin)
        get_res = self.client.get(profile_url)
        self.assertEqual(get_res.status_code, 200)
        self.assertContains(get_res, "Profile &amp; Settings")
        self.assertContains(get_res, "MS")

        # Update profile details + upload avatar
        update_res = self.client.post(
            profile_url,
            {
                "form_type": "profile",
                "first_name": "Elena",
                "last_name": "Reyes",
                "email": "elena.reyes@campus.edu",
                "department": "Campus Facilities Office",
                "phone_number": "0917-555-0199",
                "avatar": make_portal_test_image("admin_avatar.png"),
            },
            follow=True,
        )
        self.assertEqual(update_res.status_code, 200)
        self.assertContains(update_res, "Profile updated.")
        self.admin.refresh_from_db()
        self.assertEqual(self.admin.full_name, "Elena Reyes")
        self.assertEqual(self.admin.email, "elena.reyes@campus.edu")
        self.assertEqual(self.admin.department, "Campus Facilities Office")
        self.assertTrue(bool(self.admin.avatar))

        # Avatar image renders on dashboard topbar
        dash_res = self.client.get(reverse("portal-dashboard"))
        self.assertContains(dash_res, self.admin.avatar.url)

        # Remove avatar cleanly
        rm_res = self.client.post(remove_avatar_url, follow=True)
        self.assertEqual(rm_res.status_code, 200)
        self.assertContains(rm_res, "Profile picture removed.")
        self.admin.refresh_from_db()
        self.assertFalse(bool(self.admin.avatar))

        # Change password & preserve active session
        pw_res = self.client.post(
            profile_url,
            {
                "form_type": "password",
                "old_password": "Password123!",
                "new_password1": "NewStrongPass99!",
                "new_password2": "NewStrongPass99!",
            },
            follow=True,
        )
        self.assertEqual(pw_res.status_code, 200)
        self.assertContains(pw_res, "Password updated successfully.")
        self.assertEqual(self.client.get(profile_url).status_code, 200)
        self.admin.refresh_from_db()
        self.assertTrue(self.admin.check_password("NewStrongPass99!"))
