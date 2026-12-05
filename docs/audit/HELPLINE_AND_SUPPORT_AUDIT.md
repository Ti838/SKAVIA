# SKAVIA — Helpline & Customer/Worker Support Audit

**Scope:** Database (`supabase/migrations`), Admin Web (`admin-web/src`), Flutter Mobile (`lib/`).

## 1. Existing vs. Missing Database Objects & RLS
- **Existing Tables (`supabase/migrations/20261204000008_messaging_notifications_reviews_and_disputes.sql`):**
  - `public.complaints` (`L95-107`): `complaint_id`, `filed_by`, `service_request_id`, `project_id`, `branch_id`, `assigned_to`, `category`, `description`, `status` (DEFAULT `'Open'`), `created_at`, `updated_at`.
  - `public.disputes` (`L109-117`): `dispute_id`, `complaint_id` (`UNIQUE`), `assigned_admin_id`, `status` (DEFAULT `'Investigating'`), `resolution`, `resolved_at`, `created_at`.
  - `public.dispute_notes` (`L119-126`): `note_id`, `dispute_id`, `author_id`, `note_type` CHECK `('Internal', 'Decision', 'RefundRecommendation')`, `content`, `created_at`.
  - `public.contact_inquiries` (`L128-137`): `inquiry_id`, `name`, `contact`, `inquiry_type`, `branch_code`, `message`, `status` CHECK `('New', 'Reviewed', 'Closed')`, `created_at`.
- **Phantom Constants (`lib/core/constants/database_tables.dart:63-64`):** `supportTickets = 'support_tickets'` and `ticketMessages = 'ticket_messages'` exist as Dart constants **only** — neither table exists in PostgreSQL.
- **RLS (`supabase/migrations/20261204000012_indexes_and_rls_policies.sql`):**
  - `complaints` (`L364-365`): Owner `SELECT` & `INSERT` (`filed_by = public.skavia_uid()`). **No `UPDATE` policy**.
  - `disputes` (`L366-367`): Owner `SELECT` only via `complaints.filed_by`.
  - `dispute_notes` (`L131`): RLS enabled with **zero** policies (`service_role` only).
  - `contact_inquiries` (`L368`): `service_role` only.
- **RPCs:** Zero support/ticket/dispute/inquiry RPCs exist.

## 2. Feature Classification Matrix

| Capability | Classification | Observed Evidence / File:Line | Risk / Missing Functionality |
|---|---|---|---|
| **Customer Complaint Submission** | **IMPLEMENTED AND VERIFIED** (Basic) | `lib/features/reviews/presentation/screens/submit_complaint_screen.dart:15-342`, `complaint_remote_datasource.dart:10-129`, `booking_timeline_screen.dart:487-495` | Categories limited to `['Work Quality', 'Delay', 'Behavior', 'Billing']`; offline queue replay wired (`offline_sync_replay_handler.dart:66-70`). |
| **Worker Support Differentiation** | **NOT IMPLEMENTED** | `active_job_screen.dart:253-263` opens identical `SubmitComplaintScreen` | No worker categories (payout, verification, client no-show, technical). |
| **Ticket Attachments (Photos/Files)** | **NOT IMPLEMENTED** | Absent in `complaints` SQL, `ComplaintRemoteDataSource`, and `SubmitComplaintScreen` | **Contradiction:** `FaqScreen.tsx:43` still claims *"submit a structured dispute or complaint with photos directly through the mobile app"*. |
| **Unique Ticket Number Display** | **NOT IMPLEMENTED** | `submit_complaint_screen.dart:96` sets UUID `complaint_id`; `L259-335` never shows an ID | No human-readable `TKT-*` code. |
| **Ticket Replies, Reopening & Tracking** | **NOT IMPLEMENTED** | `submit_complaint_screen.dart:259-335`, no `ticket_messages` table, no `UPDATE` RLS on `complaints` | Users see static complaint status badge only; cannot reply, view `dispute_notes`, or reopen resolved cases. |
| **Ticket Lifecycle (`OPEN -> ASSIGNED -> IN_PROGRESS -> WAITING_FOR_USER -> RESOLVED -> CLOSED`)** | **NOT IMPLEMENTED** | `complaints.status` only uses `'Open'`/`'Resolved'`/`'Dismissed'`; `disputes.status` uses `'Investigating'`/`'Resolved'`/`'Dismissed'` | Missing `ASSIGNED`, `IN_PROGRESS`, `WAITING_FOR_USER`, `CLOSED`, `REOPENED` transitions. |
| **Admin Dispute Queue & Resolution** | **PARTIALLY IMPLEMENTED** | `GET /api/admin/disputes`, `POST /api/admin/disputes/[id]/resolve`, `operations-dispatch-store.ts:309-508`, `DisputesScreen.tsx:13-235` | `listDisputes` auto-promotes up to 50 open complaints to `Investigating`; `/resolve` creates `dispute_notes` & `REFUND_APPROVAL`. **Missing:** assignment/reassignment, priority, search/filter UI (`DisputesScreen.tsx:31-32` passes no query params), escalation, SLA tracking, standalone notes, user notification on resolve. |
| **Flutter Admin Dispute Actions** | **UI ONLY / BLOCKED** | `admin_remote_datasource.dart:99-122`, `dispute_resolution_screen.dart:12-271` | `resolveDispute` throws `UnsupportedError` (locked to Admin Web). |
| **Public Contact Form -> Admin Inbox** | **PARTIALLY IMPLEMENTED** (Write-only) | `ContactScreen.tsx` -> `POST /api/public/contact` -> `contact_inquiries` | **No Admin API/UI** reads `contact_inquiries`; **no email/notification** fires on submit. |
| **RBAC Permission Dead Keys** | **BACKEND ONLY** | `rbac.ts:50-51,76-77` defines `complaint.view`/`complaint.manage` | Zero API routes enforce `complaint.*`; `Branch Manager` has `dispute.view` only (`L78`), cannot resolve. |

## 3. Helpline Channels Configuration Status

| Channel | Real Status | Exact Code Evidence & Contradictions |
|---|---|---|
| **Official Support Email** | **IMPLEMENTED BUT INCONSISTENT** | Uses `timonbiswas33@gmail.com` across Flutter (`app_constants.dart:8`, `support_faq_screen.dart:204`, `customer_dashboard_screen.dart:107`, `settings_screen.dart:60`, `main_scaffold_screen.dart:532`, `app_release_model.dart:139`) & Web (`ContactScreen.tsx:156`, `FaqScreen.tsx:43`, `privacy/page.tsx:28`). **Bug:** `release-validator.ts:323` hardcodes `'support@skavia.com'` when a release exists vs `process.env.SKAVIA_SUPPORT_EMAIL \|\| 'timonbiswas33@gmail.com'` (`L262-263`) when none exists. |
| **Telephone Helpline** | **NOT CONFIGURED** (with fake/UI contradictions) | `app_constants.dart:7` is `''`; `ContactScreen.tsx:138` says `"Phone hotline: Unconfigured"`. **Bugs:** (1) `release-validator.ts:322` hardcodes `helpline: '16524'` when a release exists; (2) `app_language_service.dart:106,223`, `dashboard_trust_safety_section.dart:211`, and `profile_menu_section.dart:273-277` still label it `"24/7 Helpline"` / `"Emergency dispatch support hotline"`; (3) `active_job_screen.dart:288-292` falls back to dialing `tel:` with empty `supportHelpline` if `clientPhone` is blank. |
| **In-App Support** | **PARTIALLY IMPLEMENTED** | Static 6-question FAQ + `mailto:` + one-way complaint form (`support_faq_screen.dart`, `submit_complaint_screen.dart`). |
| **Contact Form** | **IMPLEMENTED BUT DISCONNECTED** | Saves to `contact_inquiries` (`POST /api/public/contact`), zero staff inbox/alerting. |
| **Live Support Chat** | **NOT CONFIGURED** | `conversations`/`messages` are strictly booking/bid/match/project peer chat (`20261205000018`), zero support-agent chat. |
