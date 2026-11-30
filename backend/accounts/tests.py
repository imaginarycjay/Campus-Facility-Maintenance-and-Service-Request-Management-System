from django.contrib.auth import get_user_model
from django.urls import reverse
from rest_framework import status
from rest_framework.test import APITestCase

User = get_user_model()


class AccountsAuthTests(APITestCase):
    def setUp(self):
        self.admin = User.objects.create_user(
            username="admin_test",
            password="StrongPassword123!",
            role=User.Role.ADMIN,
            is_staff=True,
        )
        self.tech = User.objects.create_user(
            username="tech_test",
            password="StrongPassword123!",
            role=User.Role.TECHNICIAN,
            first_name="Juan",
            last_name="Dela Cruz",
        )
        self.requester = User.objects.create_user(
            username="student_test",
            password="StrongPassword123!",
            role=User.Role.REQUESTER,
        )

    def test_login_valid_credentials_returns_token_and_user(self):
        response = self.client.post(
            reverse("auth-login"),
            {"username": "student_test", "password": "StrongPassword123!"},
        )
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertIn("token", response.data)
        self.assertEqual(response.data["user"]["role"], User.Role.REQUESTER)

    def test_login_invalid_credentials_returns_400(self):
        response = self.client.post(
            reverse("auth-login"),
            {"username": "student_test", "password": "WrongPassword!"},
        )
        self.assertEqual(response.status_code, status.HTTP_400_BAD_REQUEST)
        self.assertIn("detail", response.data)

    def test_me_requires_auth_and_logout_revokes_token(self):
        # Unauthenticated request is rejected
        unauth = self.client.get(reverse("auth-me"))
        self.assertEqual(unauth.status_code, status.HTTP_401_UNAUTHORIZED)

        # Login and use token
        login = self.client.post(
            reverse("auth-login"),
            {"username": "student_test", "password": "StrongPassword123!"},
        )
        token = login.data["token"]
        self.client.credentials(HTTP_AUTHORIZATION=f"Token {token}")

        me_res = self.client.get(reverse("auth-me"))
        self.assertEqual(me_res.status_code, status.HTTP_200_OK)
        self.assertEqual(me_res.data["username"], "student_test")

        # Logout revokes token immediately
        logout_res = self.client.post(reverse("auth-logout"))
        self.assertEqual(logout_res.status_code, status.HTTP_200_OK)

        after_logout = self.client.get(reverse("auth-me"))
        self.assertEqual(after_logout.status_code, status.HTTP_401_UNAUTHORIZED)

    def test_register_always_forces_requester_role(self):
        response = self.client.post(
            reverse("auth-register"),
            {
                "username": "new_student",
                "password": "SafePassword123!",
                "email": "new@campus.edu",
                "role": "ADMIN",  # Should be ignored server-side
            },
        )
        self.assertEqual(response.status_code, status.HTTP_201_CREATED)
        self.assertEqual(response.data["user"]["role"], User.Role.REQUESTER)
        created = User.objects.get(username="new_student")
        self.assertEqual(created.role, User.Role.REQUESTER)

    def test_technician_list_admin_only(self):
        # Requester gets 403
        self.client.force_authenticate(user=self.requester)
        res_req = self.client.get(reverse("auth-technicians"))
        self.assertEqual(res_req.status_code, status.HTTP_403_FORBIDDEN)

        # Admin gets 200 with technician data
        self.client.force_authenticate(user=self.admin)
        res_admin = self.client.get(reverse("auth-technicians"))
        self.assertEqual(res_admin.status_code, status.HTTP_200_OK)
        self.assertEqual(res_admin.data["count"], 1)
        self.assertEqual(res_admin.data["results"][0]["username"], "tech_test")
