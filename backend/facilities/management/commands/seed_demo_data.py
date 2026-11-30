from django.contrib.auth import get_user_model
from django.core.management.base import BaseCommand

from facilities.models import Building, MaintenanceCategory, Room
from maintenance.models import ServiceRequest
from maintenance.services import (
    assign_service_request,
    create_service_request,
    transition_service_request,
)

User = get_user_model()


class Command(BaseCommand):
    help = "Seeds representative non-sensitive demo users, buildings, rooms, categories, and sample tickets."

    def handle(self, *args, **options):
        self._seed_users()
        self._seed_facilities()
        self._seed_sample_requests()
        self.stdout.write(self.style.SUCCESS("Demo data seeded successfully."))

    def _seed_users(self):
        demo_users = [
            {
                "username": "admin1",
                "password": "AdminPass123!",
                "email": "admin@campus.edu",
                "first_name": "Maria",
                "last_name": "Santos",
                "role": User.Role.ADMIN,
                "department": "Facilities Management Office",
                "phone_number": "0917-000-0001",
                "is_staff": True,
                "is_superuser": True,
            },
            {
                "username": "tech1",
                "password": "TechPass123!",
                "email": "tech1@campus.edu",
                "first_name": "Juan",
                "last_name": "Dela Cruz",
                "role": User.Role.TECHNICIAN,
                "department": "Electrical & General Maintenance",
                "phone_number": "0917-000-0002",
                "is_staff": False,
                "is_superuser": False,
            },
            {
                "username": "tech2",
                "password": "TechPass123!",
                "email": "tech2@campus.edu",
                "first_name": "Carlo",
                "last_name": "Reyes",
                "role": User.Role.TECHNICIAN,
                "department": "IT & Classroom Equipment Support",
                "phone_number": "0917-000-0003",
                "is_staff": False,
                "is_superuser": False,
            },
            {
                "username": "requester1",
                "password": "StudentPass123!",
                "email": "student1@campus.edu",
                "first_name": "Alex",
                "last_name": "Garcia",
                "role": User.Role.REQUESTER,
                "department": "BS Computer Science",
                "phone_number": "0917-000-0004",
                "is_staff": False,
                "is_superuser": False,
            },
        ]

        for entry in demo_users:
            password = entry.pop("password")
            user, created = User.objects.get_or_create(
                username=entry["username"],
                defaults=entry,
            )
            if created:
                user.set_password(password)
                user.save()
                self.stdout.write(f"  Created user: {user.username} ({user.role})")
            else:
                self.stdout.write(f"  User exists:  {user.username} ({user.role})")

    def _seed_facilities(self):
        buildings_data = [
            ("MAIN", "Main Academic Building", "Central administrative offices and lecture rooms."),
            ("ENGG", "Engineering & IT Building", "Computer laboratories, server rooms, and classrooms."),
            ("SCI", "Science & Laboratory Wing", "Chemistry, physics, and biology labs."),
        ]
        buildings = {}
        for code, name, desc in buildings_data:
            bldg, _ = Building.objects.get_or_create(
                code=code, defaults={"name": name, "description": desc}
            )
            buildings[code] = bldg

        rooms_data = [
            ("MAIN", "101", "1st Floor", Room.RoomType.CLASSROOM),
            ("MAIN", "102", "1st Floor", Room.RoomType.OFFICE),
            ("MAIN", "CR-1F", "1st Floor", Room.RoomType.RESTROOM),
            ("ENGG", "201", "2nd Floor", Room.RoomType.LABORATORY),
            ("ENGG", "202", "2nd Floor", Room.RoomType.LABORATORY),
            ("ENGG", "205", "2nd Floor", Room.RoomType.CLASSROOM),
            ("SCI", "301", "3rd Floor", Room.RoomType.LABORATORY),
            ("SCI", "302", "3rd Floor", Room.RoomType.CLASSROOM),
            ("SCI", "LOBBY", "Ground Floor", Room.RoomType.COMMON_AREA),
        ]
        for bcode, rnum, floor, rtype in rooms_data:
            Room.objects.get_or_create(
                building=buildings[bcode],
                room_number=rnum,
                defaults={"floor": floor, "room_type": rtype},
            )

        categories_data = [
            ("Electrical", "Lights, switches, outlets, circuit breakers, and wiring."),
            ("Plumbing", "Leaking faucets, pipes, sinks, toilets, and drainage."),
            ("IT Equipment", "Projectors, lab PCs, Wi-Fi access points, and AV hardware."),
            ("Furniture", "Desks, chairs, whiteboards, cabinets, and door locks."),
            ("HVAC / Air Conditioning", "Aircon units, exhaust fans, and ventilation issues."),
        ]
        for cname, cdesc in categories_data:
            MaintenanceCategory.objects.get_or_create(
                name=cname, defaults={"description": cdesc}
            )

    def _seed_sample_requests(self):
        if ServiceRequest.objects.exists():
            self.stdout.write("  Sample service requests already exist; skipping.")
            return

        requester = User.objects.get(username="requester1")
        admin = User.objects.get(username="admin1")
        tech1 = User.objects.get(username="tech1")
        tech2 = User.objects.get(username="tech2")

        room_201 = Room.objects.get(building__code="ENGG", room_number="201")
        room_101 = Room.objects.get(building__code="MAIN", room_number="101")
        room_cr = Room.objects.get(building__code="MAIN", room_number="CR-1F")

        cat_it = MaintenanceCategory.objects.get(name="IT Equipment")
        cat_elec = MaintenanceCategory.objects.get(name="Electrical")
        cat_plumb = MaintenanceCategory.objects.get(name="Plumbing")

        # 1. Freshly Submitted request (waiting for Admin review)
        create_service_request(
            requester=requester,
            room=room_201,
            category=cat_it,
            title="Ceiling projector HDMI port loose",
            description="Projector flickers and loses signal whenever the HDMI cable moves.",
            priority=ServiceRequest.Priority.HIGH,
        )

        # 2. Request currently In Progress by tech1
        req2 = create_service_request(
            requester=requester,
            room=room_101,
            category=cat_elec,
            title="Flickering fluorescent light near whiteboard",
            description="Front-left ceiling lamp blinks continuously during lectures.",
            priority=ServiceRequest.Priority.MEDIUM,
        )
        transition_service_request(
            service_request=req2,
            to_status=ServiceRequest.Status.UNDER_REVIEW,
            actor=admin,
            remarks="Verified report with building custodian.",
        )
        assign_service_request(
            service_request=req2,
            technician=tech1,
            actor=admin,
            priority=ServiceRequest.Priority.MEDIUM,
        )
        transition_service_request(
            service_request=req2,
            to_status=ServiceRequest.Status.IN_PROGRESS,
            actor=tech1,
            remarks="Inspecting ballast and starter unit.",
        )

        # 3. Completed request (ready for Requester acknowledgment)
        req3 = create_service_request(
            requester=requester,
            room=room_cr,
            category=cat_plumb,
            title="Leaking sink faucet in 1st floor restroom",
            description="Second sink faucet drips continuously even when tightly shut.",
            priority=ServiceRequest.Priority.HIGH,
        )
        transition_service_request(
            service_request=req3,
            to_status=ServiceRequest.Status.UNDER_REVIEW,
            actor=admin,
            remarks="Confirmed active leak.",
        )
        assign_service_request(
            service_request=req3,
            technician=tech2,
            actor=admin,
            priority=ServiceRequest.Priority.HIGH,
        )
        transition_service_request(
            service_request=req3,
            to_status=ServiceRequest.Status.IN_PROGRESS,
            actor=tech2,
            remarks="Shut off angle valve and disassembled faucet.",
        )
        transition_service_request(
            service_request=req3,
            to_status=ServiceRequest.Status.COMPLETED,
            actor=tech2,
            work_notes="Replaced worn rubber washer and tested for 10 minutes with zero leaks.",
            remarks="Leak fully resolved.",
        )
        self.stdout.write("  Created 3 sample service requests across workflow stages.")
