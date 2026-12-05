# SKAVIA — Prioritized Business Operations & Security Remediation Plan

**Execution Policy:** All phases below are **PROPOSED ONLY** — ZERO source code, migrations, permissions, or live services will be modified until explicit approval is granted per phase.

## Phase 0 — Critical Pre-Production Security & Runtime Hotfixes (Priority P0)
1. **Define Missing `public.is_skavia_admin()` SQL Function (`SQLSTATE 42883` blocker):**
   - `20261205000018_chat_scoping_and_review_integrity.sql:95` calls `public.is_skavia_admin()`, which does not exist in PostgreSQL (`conversations` updates by authenticated users will fail). Create `public.is_skavia_admin()` (`SECURITY DEFINER`, `SET search_path = pg_catalog, public`, `REVOKE ALL FROM PUBLIC, anon`) in Migration 19.
2. **Close `user_sessions` RLS Privilege-Escalation Gap:**
   - Replace `"User Sessions Owner Access"` (`migration 12:187`) so `authenticated` users cannot update `app_scope = 'admin_web'` rows or mutate `step_up_expires_at`, `revoked_at`, `is_revoked`, `expires_at`, `permission_version_snapshot`.
   - Sync `identity-store.ts:369-378,598-601` (`is_revoked = true` alongside `revoked_at`) and enforce `if (session.is_revoked || session.revoked_at)` in `session.ts:99`.
3. **Protect `organization_profiles` Privileged Fields Trigger & `/api/public/portal` Isolation:**
   - Add `BEFORE UPDATE` trigger on `organization_profiles` preventing owner self-modification of `verification_status` / `is_active`.
   - Enforce `users.status = 'Active'` + `account_status = 'active'` and role/portal scoping inside `/api/public/portal`; fix `portal/route.ts:321` column bug (`ledger_entry_id` -> `ledger_id`).
4. **Fix `/api/admin/**` Cross-Branch IDORs, Security Gate Gaps & Truncation:**
   - Enforce `requirePrimarySuperAdmin: true` & step-up on `security/{audit-logs,incidents,sessions,settings}`; add `/notifications` to `ADMIN_ROUTES_PREFIXES` (`middleware.ts`) & `robots.ts`; fix `services/route.ts` (`existingCategory.branch_id` AND `input.branchId`), `workers/[id]/route.ts`, `bookings/[id]/route.ts` / `teams/route.ts` branch-worker verification, SQL `.eq('branch_id', ...)` pre-filtering before `.limit()`, and `release-validator.ts:322-323` bogus `'16524'`/`'support@skavia.com'` defaults.

## Phase 1 — Centralized Email Service (Brevo + Resend) & Admin Invitation Hardening
1. Integrate **Brevo Transactional Email API** alongside existing **Resend HTTP API** and **Nodemailer SMTP** inside a unified `admin-web/src/server/services/email.ts` layer (`email_delivery_logs`, idempotency keys, webhook signature verification, rate limiting, `RESEND_FROM` & `BREVO_*` in `.env.example`), removing any silent fallbacks.
2. Harden `admin_invitations`: atomic single-use CAS transition (block concurrent `SetupInProgress`), exclude `PendingApproval` from client expiry masking (`invitations-store.ts:30-32`), validate active branch UUIDs at invite creation, prevent duplicate pending invites for `lower(email)`, and honor `ADMIN_INVITE_TTL_HOURS`.

## Phase 2 — Genuine Payment Receipts, Credit Notes & Reconciliation Accuracy
1. Add `public.payment_receipts` (`RCP-YYYYMM-...`) & `public.credit_notes` linked 1:1 to verified `payments` / completed `refund_requests` (never generated for Pending/Failed/Cancelled/COD).
2. Implement server/client PDF receipt & invoice downloads across both Mobile and Admin Web (`/api/public/receipts/[id]/pdf`), fix synthetic invoice taps on unpaid rows in Flutter and `.txt`/cancelled receipt bugs in `CustomerPortalScreen.tsx`, send transactional email receipts, and fix `runReconciliation` partial-refund + cash-commission math.

## Phase 3 — Real Helpline & 6-Stage Support Ticketing System
1. Implement PostgreSQL `support_tickets`, `ticket_messages`, `ticket_attachments` (backing existing `database_tables.dart:63-64` constants) + `contact_inquiries` Admin Inbox API/UI.
2. Enforce `OPEN -> ASSIGNED -> IN_PROGRESS -> WAITING_FOR_USER -> RESOLVED -> CLOSED` (+ reopen), customer vs. worker issue categories, private `Internal` staff notes vs. user-visible replies, priority/escalation/SLA timestamps, and email/push notifications.

## Phase 4 — Separate Portal URL Architecture (`/customer`, `/worker`, `/business`, `/team-leader`, `/super-admin`, `/company-admin`, `/branch-manager`, `/staff`, `/hr`, `/finance`, `/support`, `/system-admin`)
1. Establish dedicated route groups, portal-specific login gates, server-side per-page/API authorization (`page.tsx` + `middleware.ts`), and cross-portal isolation tests (preserving backwards-compatible redirects for existing URLs where approved).

## Phase 5 — Internal Departments, Staff Recruitment, Onboarding (`SKV-STF-*`) & HR Portal
1. Define approved internal `departments`, `staff_profiles` (strictly separate from `worker_profiles`), `job_postings`, `job_applications` + resume bucket, `staff_invitations` (single-use expiring email flow), `staff_attendance`, `staff_leave_requests`, `staff_schedules`, and `internal_announcements` + dedicated `/hr` and `/staff` portals.

## Phase 6 — Cross-Portal Security, Email & E2E Test Suite
1. Execute automated cross-portal isolation tests, RBAC/IDOR penetration checks, live email (Brevo/Resend) tests once credentials are provisioned, and Playwright/Flutter verification.
