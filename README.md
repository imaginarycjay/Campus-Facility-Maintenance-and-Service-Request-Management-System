# Diortho

Campus Facility Maintenance and Service Request Management System.

Diortho (from Greek *diorthosis*, meaning "setting right" or "restoration") is a web and mobile platform for reporting, dispatching, and verifying campus facility repairs. Students and staff report issues through the Android app, maintenance administrators review and assign work through the web portal, and technicians document repairs with work notes and photo evidence.

---

## Live Access and Downloads

| Component | Access |
| :--- | :--- |
| **Admin Web Portal** | https://campus-maintenance-api-cswm.onrender.com/ |
| **Android APK (Release)** | [Download latest APK from GitHub Releases](https://github.com/imaginarycjay/Campus-Facility-Maintenance-and-Service-Request-Management-System/releases/latest) |
| **API Documentation (Swagger)** | https://campus-maintenance-api-cswm.onrender.com/api/docs/ |
| **Health Check Endpoint** | https://campus-maintenance-api-cswm.onrender.com/api/health/ |

Note: The backend runs on Render's free tier. If the instance has been idle, the first request may take 30 to 50 seconds to wake up.

---

## Installing the Android App

1. Open the [GitHub Releases](https://github.com/imaginarycjay/Campus-Facility-Maintenance-and-Service-Request-Management-System/releases/latest) page on your Android device (or download on a PC and transfer to your phone).
2. Download the attached `app-release.apk` file under **Assets**.
3. Open the downloaded APK on Android. If prompted, allow installation from unknown sources for your browser or file manager.
4. Launch **Diortho** from your home screen. No USB cable or local server setup is required; the release APK connects directly to the live Render backend.

---

## Demo Accounts

The database is seeded with representative accounts for evaluation:

| Role | Username | Password | Access Point |
| :--- | :--- | :--- | :--- |
| Maintenance Administrator | `admin1` | `AdminPass123!` | Admin Web Portal |
| Technician 1 | `tech1` | `TechPass123!` | Diortho Android App |
| Technician 2 | `tech2` | `TechPass123!` | Diortho Android App |
| Requester (Student) | `requester1` | `StudentPass123!` | Diortho Android App |

Requesters can also self-register from the Android app sign-in screen. Administrator and Technician accounts are provisioned internally for security.

---

## How to Use the Application

### Request Workflow Lifecycle

Every service request follows a controlled state sequence enforced server-side with full audit history:

```text
SUBMITTED -> UNDER_REVIEW -> ASSIGNED -> IN_PROGRESS -> COMPLETED -> CLOSED
```

1. **Submitted**: Created by a Requester via mobile with location, category, priority, description, and optional Before photo.
2. **Under Review**: Verified by a Maintenance Administrator on the web portal.
3. **Assigned**: Dispatched by an Administrator to an active Technician with an assigned priority.
4. **In Progress**: Technician starts on-site work via mobile.
5. **Completed**: Technician submits required repair notes and optional After photo via mobile.
6. **Closed**: Requester acknowledges the repair on mobile (or an Administrator closes the ticket on web).

---

### 1. Requester Guide (Android App)

1. **Sign In or Register**
   - Open the **Diortho** app and sign in with `requester1` / `StudentPass123!`, or tap **Create Requester Account** to register a new account.
2. **Browse Campus Requests and Your Own Tickets**
   - On the **Requests** tab, switch between **Campus** (all campus-wide facility tickets, read-only for other users' posts so you can check if an issue was already reported) and **My Requests** (only tickets you submitted).
   - Use the search bar and status filter chips (`All`, `Submitted`, `Under Review`, `Assigned`, `In Progress`, `Completed`, `Closed`) to locate specific tickets.
3. **Submit a New Service Request**
   - Tap **New Request**.
   - Select the **Building**, **Room / Area**, **Maintenance Category**, and **Priority**.
   - Enter an **Issue Title** and **Description**.
   - Optionally attach a **Before Photo** from your camera or gallery, then tap **Submit Request**.
4. **Track Progress and Acknowledge Resolution**
   - Tap any ticket to view its metadata, photographic evidence, and status history timeline.
   - While your own ticket is in `Submitted` status, you can edit it or add Before photos.
   - Once a technician marks your ticket `Completed`, open it and tap **Acknowledge Resolution** to confirm the fix and move it to `Closed`.
5. **Alerts and Profile**
   - Open the **Alerts** tab to view status updates and tap any notification to jump directly to the ticket.
   - Open the **Profile** tab to edit your contact details, upload a profile photo, or sign out.

---

### 2. Technician Guide (Android App)

1. **Sign In**
   - Sign in on the **Diortho** app using `tech1` or `tech2` (`TechPass123!`).
2. **View Assigned Jobs**
   - The **Jobs** tab displays only service requests assigned to your account, summarized by `Assigned`, `In Progress`, and `Done` counts.
3. **Start Maintenance Work**
   - Open an `Assigned` ticket, review the room location, description, and Before photos, then tap **Start Work** to transition the job to `In Progress`.
4. **Document and Complete a Repair**
   - While a job is `In Progress`, tap **Mark Completed**.
   - Enter required **Work Completed Notes** describing the repair and verification performed.
   - Attach an **After Photo** using your camera or gallery, then tap **Submit Completion**.
   - The requester and administrator are notified automatically.

---

### 3. Maintenance Administrator Guide (Web Portal)

1. **Sign In**
   - Open https://campus-maintenance-api-cswm.onrender.com/ in a desktop or mobile browser and sign in with `admin1` / `AdminPass123!`.
2. **Monitor Dashboard**
   - Review the **Overview** metrics, technician workload, **Open Requests** queue, **Recent Activity** feed, and **Resolution Monitoring** gauge.
3. **Triage and Assign Requests**
   - Open **Requests** from the left sidebar or click **View** on any open ticket.
   - Click **Move to Under Review** on newly submitted tickets.
   - Select an active **Technician** and **Priority**, then submit the assignment form to dispatch the job.
   - Upload additional evidence or close completed tickets directly from the ticket detail page if needed.
4. **Manage Campus Facilities**
   - Open **Facilities** to add, edit, activate, or deactivate **Buildings**, **Rooms**, and **Maintenance Categories**.
   - Deactivating or reactivating a building automatically cascades the active status to all rooms inside that building.
5. **Reports and Notifications**
   - Open **Reports** to review category/building breakdowns, technician workload, unresolved tickets, and average turnaround hours. Click **Export CSV** to download all ticket records.
   - Open **Notifications** via the topbar bell icon to review incoming submissions and completions, and click **Mark All as Read** when unread alerts are present.
6. **Profile and Security**
   - Open **Settings > Profile & Security** (or the top-right account menu) to update administrator profile details, change your profile photo, or update your password.

---

## System Architecture and Stack

| Layer | Technology |
| :--- | :--- |
| Backend API & Web Portal | Python 3.12, Django 5.2, Django REST Framework 3.16 |
| Database & Persistent Media | PostgreSQL 16 (`StoredMediaFile` database storage in production) |
| Web Frontend | Django Templates, Bootstrap 5, custom Diortho CSS design system |
| Mobile Client | Flutter 3 (Dart), Provider, Dio, FlutterSecureStorage, ImagePicker |
| API Specification | OpenAPI 3 via `drf-spectacular` |
| Deployment | Render Web Service (Gunicorn + WhiteNoise) and Render PostgreSQL |

---

## Repository Structure

```text
campus-maintenance/
  backend/
    accounts/        # Custom User model (REQUESTER, TECHNICIAN, ADMIN) and Auth API
    facilities/      # Buildings, Rooms, MaintenanceCategories, and seed_demo_data command
    maintenance/     # ServiceRequests, workflow service layer, attachments, notifications, reports
    web_portal/      # Session-authenticated Admin Web Portal templates, views, forms, and static CSS
    config/          # Django settings, URL routing, and WSGI/ASGI entrypoints
  mobile/
    lib/             # Flutter app (auth, requester, technician, notifications, providers, widgets)
    android/         # Android Gradle configuration, manifest, and launcher icons
    test/            # Flutter model and widget tests
  render.yaml        # Render deployment blueprint
```

---

## Local Development Setup

### Backend (Django + PostgreSQL)

```powershell
cd backend
python -m venv .venv
.\.venv\Scripts\Activate.ps1
pip install -r requirements.txt
```

Configure `backend/.env` with your local PostgreSQL credentials (`DB_NAME`, `DB_USER`, `DB_PASSWORD`, `DB_HOST`, `DB_PORT`, `SECRET_KEY`, `DEBUG=True`), then initialize the database:

```powershell
python manage.py migrate
python manage.py seed_demo_data
python manage.py collectstatic --no-input
python manage.py runserver
```

### Mobile (Flutter)

```powershell
cd mobile
flutter pub get
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000
```

To build a standalone release APK targeting the Render backend:

```powershell
cd mobile
$env:JAVA_TOOL_OPTIONS = "-Djava.net.preferIPv4Stack=true"
flutter build apk --release --dart-define=API_BASE_URL=https://campus-maintenance-api-cswm.onrender.com
```

---

## Running Automated Tests

```powershell
# Backend tests (accounts, facilities, maintenance workflow, web portal)
cd backend
.\.venv\Scripts\python.exe manage.py test -v 2

# Mobile static analysis and unit/widget tests
cd mobile
flutter analyze --no-pub
flutter test --no-pub -r expanded
```
