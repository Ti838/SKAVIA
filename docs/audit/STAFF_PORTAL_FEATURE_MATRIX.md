# SKAVIA — Internal Staff Portal Feature Matrix

**Target Route Audited:** Dedicated `/staff` Portal with private employee modules.

| Module | Classification | Observed Implementation State |
|---|---|---|
| **Dedicated `/staff` Portal URL & Login** | **NOT IMPLEMENTED** | Absent in `admin-web/src/app` and `middleware.ts`. |
| **Staff Dashboard** | **NOT IMPLEMENTED** | Zero internal employee widgets or routes exist. |
| **My Profile (`SKV-STF-*`, Dept, Reporting Manager)** | **NOT IMPLEMENTED** | Only Marketplace Worker profile (`/worker-console`) & Admin security profile (`/settings`) exist. |
| **My Attendance** | **NOT IMPLEMENTED** | Zero attendance tracking tables or endpoints. |
| **My Leave Requests & Approvals** | **NOT IMPLEMENTED** | Zero leave balance, request, or approval workflows. |
| **My Tasks (Internal Operational Tasks)** | **NOT IMPLEMENTED** | `public.tasks` (`20261204000007`) belongs strictly to marketplace customer turnkey projects. |
| **My Department & My Branch** | **NOT IMPLEMENTED** | Corporate departments do not exist; `branches` holds 8 marketplace trade verticals. |
| **Internal Announcements** | **NOT IMPLEMENTED** | `NotificationsScreen.tsx:189` broadcasts to marketplace `users` (`notifications`), not internal staff. |
| **Notifications** | **PARTIALLY IMPLEMENTED** (Marketplace Only) | `notifications` / `user_notifications` exist for app users/admins; no staff-scoped routing/push. |
| **Authorized Documents & Staff Account Settings** | **NOT IMPLEMENTED** | Only `verifications`/`project-files` buckets exist; zero employee document or staff self-service portal. |
| **Internal Support Desk** | **NOT IMPLEMENTED** | Zero internal IT/HR helpdesk ticketing exists. |
