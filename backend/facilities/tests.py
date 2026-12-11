from django.contrib.auth import get_user_model
from django.db import IntegrityError
from django.urls import reverse
from rest_framework import status
from rest_framework.test import APITestCase

from .models import Building, MaintenanceCategory, Room

User = get_user_model()


class FacilitiesAPITests(APITestCase):
    def setUp(self):
        self.admin = User.objects.create_user(
            username="admin_fac",
            password="StrongPassword123!",
            role=User.Role.ADMIN,
        )
        self.requester = User.objects.create_user(
            username="student_fac",
            password="StrongPassword123!",
            role=User.Role.REQUESTER,
        )
        self.bldg = Building.objects.create(code="ENGG", name="Engineering Building")
        self.room = Room.objects.create(
            building=self.bldg,
            room_number="201",
            floor="2nd Floor",
            room_type=Room.RoomType.LABORATORY,
        )
        self.cat = MaintenanceCategory.objects.create(name="Electrical")

    def test_requester_can_list_but_cannot_create_building(self):
        self.client.force_authenticate(user=self.requester)
        list_res = self.client.get(reverse("building-list"))
        self.assertEqual(list_res.status_code, status.HTTP_200_OK)
        self.assertEqual(list_res.data["count"], 1)

        create_res = self.client.post(
            reverse("building-list"),
            {"code": "LIB", "name": "Library"},
        )
        self.assertEqual(create_res.status_code, status.HTTP_403_FORBIDDEN)

    def test_admin_can_create_building_and_filter_rooms(self):
        self.client.force_authenticate(user=self.admin)
        create_res = self.client.post(
            reverse("building-list"),
            {"code": "LIB", "name": "Campus Library"},
        )
        self.assertEqual(create_res.status_code, status.HTTP_201_CREATED)

        rooms_res = self.client.get(reverse("room-list"), {"building": self.bldg.id})
        self.assertEqual(rooms_res.status_code, status.HTTP_200_OK)
        self.assertEqual(rooms_res.data["count"], 1)
        self.assertEqual(rooms_res.data["results"][0]["room_number"], "201")

    def test_unique_room_per_building_constraint(self):
        with self.assertRaises(IntegrityError):
            Room.objects.create(building=self.bldg, room_number="201")

    def test_health_and_openapi_schema_accessible(self):
        health = self.client.get(reverse("api-health"))
        self.assertEqual(health.status_code, status.HTTP_200_OK)
        self.assertEqual(health.data["database"], "connected")

        schema = self.client.get(reverse("api-schema"))
        self.assertEqual(schema.status_code, status.HTTP_200_OK)

    def test_building_deactivation_cascades_to_rooms(self):
        self.client.force_authenticate(user=self.admin)
        detail_url = reverse("building-detail", args=[self.bldg.pk])

        # Deactivating building automatically deactivates its rooms
        patch_off = self.client.patch(detail_url, {"is_active": False}, format="json")
        self.assertEqual(patch_off.status_code, status.HTTP_200_OK)
        self.room.refresh_from_db()
        self.assertFalse(self.room.is_active)

        # Rooms added to an inactive building stay inactive
        room_in_closed = Room.objects.create(building=self.bldg, room_number="202")
        self.assertFalse(room_in_closed.is_active)

        # Reactivating building reactivates its rooms
        patch_on = self.client.patch(detail_url, {"is_active": True}, format="json")
        self.assertEqual(patch_on.status_code, status.HTTP_200_OK)
        self.room.refresh_from_db()
        room_in_closed.refresh_from_db()
        self.assertTrue(self.room.is_active)
        self.assertTrue(room_in_closed.is_active)
