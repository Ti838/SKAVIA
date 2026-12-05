# SKAVIA — Organizational Permission Matrix

**Sources Audited:** `supabase/seed.sql:12-160`, `admin-web/src/lib/contracts.ts:7-120`, `admin-web/src/server/auth/rbac.ts:46-263`, and all `52` files in `admin-web/src/app/api/admin/**`.

| Role / Proposed Persona | Exists in DB? | Portal Surface Allowed (`surface.ts`) | Backend Permissions (`rbac.ts`) | Critical Gaps Identified |
|---|---|---|---|---|
| **Super Admin** (`is_primary_super_admin = true`) | Yes | `superadmin`, `admin`, `local` | All `32` keys + `requirePrimarySuperAdmin` | `security/{audit-logs,incidents,sessions,settings}` omit `requirePrimarySuperAdmin`; `user_sessions` RLS lacks `admin_web` guard. |
| **Company Admin** | Yes | `admin`, `local` | `27` operational, verification, booking, team, dispute, finance & report keys | Can query security audit/incidents/sessions/settings if override granted (missing `requirePrimarySuperAdmin` + `requireStepUp: false` on reads); `admin.*` pages lack per-page SSR checks. |
| **Branch Manager** | Yes | `admin`, `local` | `11` branch-scoped read/ops keys (no `finance.*`, no `dispute.resolve`) | Cross-branch IDOR on `POST /api/admin/services` & `PATCH /api/admin/workers/[id]`; worker branch unchecked in `bookings/[id]`/`teams`; store `.limit()` pre-filter truncation. |
| **Organization / Business Client** | Yes (`Organization`, `Business Client`) | `www`, `local` (`/business-portal`) | Client project/booking/payment self-service | `organization_profiles` lacks `BEFORE UPDATE` trigger locking `verification_status`; `/api/public/portal` lacks role isolation & `Active` user check. |
| **Individual Customer** | Yes | `www`, `local` (`/customer-portal`) | Own bookings, payments, requirements, complaints | Shares unprotected `/api/public/portal` payload with Worker/Business; no web login page; synthetic `.txt` receipt download even on `Cancelled`. |
| **Worker** | Yes | `www`, `local` (`/worker-console`) | Assigned jobs, OTP verification, payouts | `/api/public/portal` fails to check `users.status = 'Active'` (suspended worker could toggle availability/verify OTP via Firebase token if unrevoked); zero verification check on `toggle_availability`. |
| **Team Leader** | **NO** (Flag `team_members.is_team_leader` only) | None on web (Flutter `/project-dashboard` only) | Project milestone/task RPCs (`submit_project_milestone`, etc.) | No dedicated `/team-leader` web portal or DB role. |
| **HR / Support / Finance / Ops / Staff Roles** | **NO** | None (`/hr`, `/support`, `/staff` missing) | None | Must be proposed, seeded, and scoped to new portal routes before Staff onboarding. |
