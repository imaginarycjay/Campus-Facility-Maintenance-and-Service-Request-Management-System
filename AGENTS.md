---
description: Diortho brand system, responsive UI invariants, and domain consistency rules for this workspace.
---

# Diortho Project Rules

## Brand & Visual Design System
- **Brand Name & Mark:** Use **Diortho** (not `CampusFix` or `Campus Maintenance Admin Portal`) and the monochrome 4-segment circular calibration ring mark (`#19191B`) across user-facing UI.
- **Palette & Chrome:** Pure white (`#FFFFFF`) surfaces, `#F5F6F8` subtle strips, `1px solid #E2E3E7` hairlines, `#19191B` primary ink, `#5A5D66` secondary ink, and **Deep Forest Teal (`#0F766E`)** primary accent (`#ECF6F5` soft tint, `#E6F4EA` / `#137333` operational/active pills).
- **Anti-Slop Constraints:** Never reintroduce generic blue wrench icons (`bi-tools`, `Icons.handyman_outlined`), dark navy sidebars, heavy card drop-shadows, trial/quota placeholder widgets, or visible developer/server-URL controls in production UI.
- **Phase Gating:** Check `SAD/recap/progress-ui-recap.md` before starting new UI work. Do **not** begin Sprint 6 documentation unless explicitly requested.

## Web Portal Responsive & Bootstrap 5 Invariants
- **No `position: absolute` inside `.table-responsive`:** Never place `.visually-hidden` `<span>` elements inside static `<th>`/`<td>` cells inside scrollable tables; they escape `.table-responsive`, expand `document.documentElement.scrollWidth`, and cause white voids/clipping when zooming out or swiping on mobile WebKit. Use `aria-label` on `<th>` instead.
- **Wrap all data tables:** Every portal `<table>` must be wrapped in `.table-responsive` (or use responsive column visibility on `< md`).
- **Mobile Offcanvas Width:** Always constrain `.offcanvas-start` on mobile (`min(304px, 84vw)`)—Bootstrap's `400px` default overflows `375px`–`390px` phones and clips close buttons/chevrons.
- **Dismissible Alerts:** Keep `.alert.alert-dismissible` flex-centered (`display: flex; align-items: center`) with `position: static` on `.btn-close` so `×` never overlaps alert borders.
- **Tabs:** Keep `.nav-tabs` single-row underline tabs (`flex-wrap: nowrap; overflow-x: auto`) so tabs never wrap with floating box borders on narrow screens.
- **Forms:** Never nest `<form>` tags in Django templates (keep separate `POST` actions like photo removal outside `multipart/form-data` forms). Always call `update_session_auth_hash(request, user)` after password changes.

## Domain & Data Consistency
- **Facility Active Cascade:** Toggling `Building.is_active` must atomically cascade to `building.rooms`. `Room.save()` must check live DB `Building.is_active` (never cached FK attributes) so active rooms cannot exist inside inactive buildings.
- **Testing & Static Assets:** After editing `web_portal/static/`, run `manage.py collectstatic --no-input` and `manage.py test -v 2` before concluding.
