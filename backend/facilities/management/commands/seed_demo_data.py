from datetime import timedelta
from pathlib import Path

from django.contrib.auth import get_user_model
from django.core.files.base import ContentFile
from django.core.management.base import BaseCommand
from django.utils import timezone

from facilities.models import Building, MaintenanceCategory, Room
from maintenance.models import RequestAttachment, ServiceRequest
from maintenance.services import (
    assign_service_request,
    create_service_request,
    transition_service_request,
)

User = get_user_model()
SEED_MEDIA_DIR = Path(__file__).resolve().parents[2] / "seed_media"


class Command(BaseCommand):
    help = "Seeds representative non-sensitive demo users, buildings, rooms, categories, and sample tickets with Before/After photos."

    def handle(self, *args, **options):
        self._seed_users()
        self._seed_facilities()
        self._seed_sample_requests()
        self.stdout.write(self.style.SUCCESS("Demo data seeded successfully."))

    def _attach_seed_photo(
        self,
        *,
        service_request: ServiceRequest,
        uploaded_by,
        filename: str,
        attachment_type: str,
        caption: str,
    ):
        file_path = SEED_MEDIA_DIR / filename
        if not file_path.exists():
            return
        attachment = RequestAttachment(
            service_request=service_request,
            uploaded_by=uploaded_by,
            attachment_type=attachment_type,
            caption=caption,
        )
        attachment.image.save(
            filename,
            ContentFile(file_path.read_bytes()),
            save=False,
        )
        attachment.save()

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

        room_101 = Room.objects.get(building__code="MAIN", room_number="101")
        room_cr = Room.objects.get(building__code="MAIN", room_number="CR-1F")
        room_201 = Room.objects.get(building__code="ENGG", room_number="201")
        room_202 = Room.objects.get(building__code="ENGG", room_number="202")
        room_205 = Room.objects.get(building__code="ENGG", room_number="205")
        room_301 = Room.objects.get(building__code="SCI", room_number="301")
        room_302 = Room.objects.get(building__code="SCI", room_number="302")

        cat_elec = MaintenanceCategory.objects.get(name="Electrical")
        cat_plumb = MaintenanceCategory.objects.get(name="Plumbing")
        cat_it = MaintenanceCategory.objects.get(name="IT Equipment")
        cat_furn = MaintenanceCategory.objects.get(name="Furniture")
        cat_hvac = MaintenanceCategory.objects.get(name="HVAC / Air Conditioning")

        now = timezone.now()

        # 5 Resolved/Completed tickets across all 5 categories, each with Before & After photos
        resolved_specs = [
            {
                "room": room_201,
                "category": cat_it,
                "title": "Ceiling projector HDMI port loose and losing signal",
                "description": "Projector flickers and shows 'No Signal' whenever the ceiling HDMI cable shifts.",
                "priority": ServiceRequest.Priority.HIGH,
                "tech": tech2,
                "before_file": "it_before.jpg",
                "before_caption": "Loose dangling HDMI cable and distorted projection",
                "after_file": "it_after.jpg",
                "after_caption": "Secured HDMI routing and verified clear projection",
                "work_notes": "Replaced HDMI coupler, secured cable along mounting pole with zip ties, and verified stable 1080p display.",
                "close": True,
                "created_hours_ago": 30,
                "turnaround_hours": 3.5,
            },
            {
                "room": room_101,
                "category": cat_elec,
                "title": "Flickering fluorescent light fixture near whiteboard",
                "description": "Front ceiling fluorescent troffer blinks continuously and one tube has burned out.",
                "priority": ServiceRequest.Priority.MEDIUM,
                "tech": tech1,
                "before_file": "electrical_before.jpg",
                "before_caption": "Dim flickering fluorescent fixture with sagging cover",
                "after_file": "electrical_after.jpg",
                "after_caption": "Installed new flat-panel LED ceiling fixture",
                "work_notes": "Removed failing ballast fixture and installed a 40W LED flat panel. Verified stable illumination.",
                "close": True,
                "created_hours_ago": 24,
                "turnaround_hours": 2.25,
            },
            {
                "room": room_cr,
                "category": cat_plumb,
                "title": "Leaking sink faucet in 1st floor restroom",
                "description": "Porcelain sink faucet drips steadily even when tightly shut, pooling water on the counter.",
                "priority": ServiceRequest.Priority.HIGH,
                "tech": tech1,
                "before_file": "plumbing_before.jpg",
                "before_caption": "Active faucet drip and pooled water around basin",
                "after_file": "plumbing_after.jpg",
                "after_caption": "Repaired faucet valve with clean dry counter",
                "work_notes": "Shut off angle valve, replaced worn rubber washer and cartridge seal, and pressure-tested for 10 minutes with zero leaks.",
                "close": True,
                "created_hours_ago": 18,
                "turnaround_hours": 1.75,
            },
            {
                "room": room_202,
                "category": cat_hvac,
                "title": "Split-type AC leaking condensation and blinking error",
                "description": "Wall-mounted aircon unit is dripping water down the wall with clogged filters and an amber fault LED.",
                "priority": ServiceRequest.Priority.URGENT,
                "tech": tech1,
                "before_file": "hvac_before.jpg",
                "before_caption": "Dusty clogged louvers and condensation drip below AC",
                "after_file": "hvac_after.jpg",
                "after_caption": "Cleaned filters, flushed drain line, green power LED normal",
                "work_notes": "Deep-cleaned intake filters and evaporator coils, flushed blocked condensate drain pipe, and verified steady 18C cooling.",
                "close": False,
                "created_hours_ago": 10,
                "turnaround_hours": 4.0,
            },
            {
                "room": room_302,
                "category": cat_furn,
                "title": "Detached wooden writing arm on student desk chair",
                "description": "Tablet-arm bracket is cracked with loose screws, making the desk unusable during lectures.",
                "priority": ServiceRequest.Priority.LOW,
                "tech": tech2,
                "before_file": "furniture_before.jpg",
                "before_caption": "Detached tablet arm hanging at an angle with loose screws",
                "after_file": "furniture_after.jpg",
                "after_caption": "Reattached oak writing arm with new carriage bolts",
                "work_notes": "Replaced damaged mounting bracket, fitted new lock-nut carriage bolts, and verified chair stability.",
                "close": False,
                "created_hours_ago": 8,
                "turnaround_hours": 1.5,
            },
        ]

        for spec in resolved_specs:
            sr = create_service_request(
                requester=requester,
                room=spec["room"],
                category=spec["category"],
                title=spec["title"],
                description=spec["description"],
                priority=spec["priority"],
            )
            self._attach_seed_photo(
                service_request=sr,
                uploaded_by=requester,
                filename=spec["before_file"],
                attachment_type=RequestAttachment.AttachmentType.BEFORE,
                caption=spec["before_caption"],
            )
            transition_service_request(
                service_request=sr,
                to_status=ServiceRequest.Status.UNDER_REVIEW,
                actor=admin,
                remarks="Reviewed report and verified location.",
            )
            assign_service_request(
                service_request=sr,
                technician=spec["tech"],
                actor=admin,
                priority=spec["priority"],
            )
            transition_service_request(
                service_request=sr,
                to_status=ServiceRequest.Status.IN_PROGRESS,
                actor=spec["tech"],
                remarks="On-site inspection and repair started.",
            )
            self._attach_seed_photo(
                service_request=sr,
                uploaded_by=spec["tech"],
                filename=spec["after_file"],
                attachment_type=RequestAttachment.AttachmentType.AFTER,
                caption=spec["after_caption"],
            )
            transition_service_request(
                service_request=sr,
                to_status=ServiceRequest.Status.COMPLETED,
                actor=spec["tech"],
                work_notes=spec["work_notes"],
                remarks="Repair completed and verified.",
            )
            if spec["close"]:
                transition_service_request(
                    service_request=sr,
                    to_status=ServiceRequest.Status.CLOSED,
                    actor=requester,
                    remarks="Confirmed resolved. Thank you!",
                )

            created_ts = now - timedelta(hours=spec["created_hours_ago"])
            completed_ts = created_ts + timedelta(hours=spec["turnaround_hours"])
            updates = {"created_at": created_ts, "completed_at": completed_ts}
            if spec["close"]:
                updates["closed_at"] = completed_ts + timedelta(minutes=30)
            ServiceRequest.objects.filter(pk=sr.pk).update(**updates)

        # Active ticket #6: Freshly SUBMITTED (for Admin triage during demo)
        pending_sr = create_service_request(
            requester=requester,
            room=room_205,
            category=cat_it,
            title="Intermittent projector display in ENGG 205",
            description="Display flickers intermittently during afternoon classes.",
            priority=ServiceRequest.Priority.MEDIUM,
        )
        self._attach_seed_photo(
            service_request=pending_sr,
            uploaded_by=requester,
            filename="it_before.jpg",
            attachment_type=RequestAttachment.AttachmentType.BEFORE,
            caption="Projector display cutting out",
        )

        # Active ticket #7: ASSIGNED to tech1 (for Technician Start Work / Complete demo)
        assigned_sr = create_service_request(
            requester=requester,
            room=room_301,
            category=cat_elec,
            title="Dim overhead light bank in Science Lab 301",
            description="Rear fluorescent bank flickers when switched on.",
            priority=ServiceRequest.Priority.HIGH,
        )
        self._attach_seed_photo(
            service_request=assigned_sr,
            uploaded_by=requester,
            filename="electrical_before.jpg",
            attachment_type=RequestAttachment.AttachmentType.BEFORE,
            caption="Overhead ceiling lamp flickering",
        )
        transition_service_request(
            service_request=assigned_sr,
            to_status=ServiceRequest.Status.UNDER_REVIEW,
            actor=admin,
            remarks="Confirmed with lab coordinator.",
        )
        assign_service_request(
            service_request=assigned_sr,
            technician=tech1,
            actor=admin,
            priority=ServiceRequest.Priority.HIGH,
        )

        self.stdout.write(
            "  Created 7 sample service requests (5 Before/After pairs + 2 active demo tickets)."
        )
