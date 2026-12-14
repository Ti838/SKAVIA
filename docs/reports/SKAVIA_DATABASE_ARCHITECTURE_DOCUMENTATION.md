# SKAVIA V1.0.0 — Database Architecture Documentation

**Database Engine:** Supabase Cloud PostgreSQL `17.11.0.003` (`ap-northeast-1`, Ref `mfsrvtvgjrwrwapkmlxg`)  
**Migration Chain:** 38 Sequential Timestamped SQL Migrations (`20261204000001` – `20261214000001`, verified `0` errors via `supabase db lint --remote`)

---

## 1. Architectural Principles

- **Authoritative Source of Truth:** All DDL, constraints, indexes, triggers, RPCs, views, and storage policies live strictly under `supabase/migrations/`.
- **Firebase-to-Supabase Identity Bridge:** PostgreSQL extracts the verified caller identity cleanly via `public.skavia_uid()` reading JWT claims populated by Firebase Auth RS256 / `sync-firebase-auth`.
- **Mandatory Row-Level Security:** Automated Vitest verification (`migrations-rls-and-docs.test.ts`) guarantees **100% of public tables have `ENABLE ROW LEVEL SECURITY`**.
- **Pinned `SECURITY DEFINER` Functions:** Sensitive RPCs pin `SET search_path = pg_catalog, public` and enforce internal caller authorization + `FOR UPDATE` row locks on financial transitions.

---

## 2. Core Entity-Relationship Model

<!-- DIAGRAM:DATABASE_ERD -->

---

## 3. Domain-Grouped Table Catalog (80+ Tables)

| Domain Module | Authoritative Tables | Key Controls & Triggers |
|---|---|---|
| **Identity & Admin Governance** | `users`, `roles` (12), `permissions` (48), `role_permissions` (115), `user_roles`, `user_permission_overrides`, `user_sessions`, `admin_profiles`, `admin_branch_assignments`, `admin_invitations`, `admin_passkeys`, `webauthn_challenges`, `admin_login_events`, `audit_logs`, `security_incidents`, `system_settings`, `system_bootstrap_state` | `system_bootstrap_state` permanently locks initial Super Admin creation once completed; immutable `audit_logs`. |
| **Branches, Catalog & Workforce** | `branches` (8), `categories` (6), `services` (18), `skills` (24), `customer_profiles`, `worker_profiles`, `worker_skills`, `portfolio_items`, `certificates`, `availability_slots`, `verifications`, `organization_profiles`, `organization_members` | `marketplace_public_profiles` view masks private contact PII from unauthenticated browsing (`mig 20261212000008`). |
| **Matching, Bookings & Projects** | `requirements`, `requirement_skills`, `requirement_analyses`, `match_results`, `post_bids`, `service_requests`, `service_request_otps`, `projects`, `teams`, `team_members`, `tasks`, `project_milestones` | `trg_assign_service_request_otp` + `trg_require_verified_job_otp_for_completion` prevent unverified completion. |
| **Messaging, Reviews & Support** | `conversations`, `messages`, `notifications`, `user_notifications`, `fcm_tokens`, `reviews`, `reputations`, `complaints`, `disputes`, `dispute_notes`, `support_tickets`, `ticket_messages`, `contact_inquiries`, `email_delivery_logs` | Direct table `INSERT` on `reviews` revoked (`submit_worker_review` enforces unique review post-completion); conversation immutable participant guard (`mig 18`). |
| **Financial Ecosystem & Double-Entry COA** | `commission_rules`, `tax_configurations`, `chart_of_accounts` (12), `document_sequences` (11), `payments`, `invoices`, `payment_receipts`, `credit_notes`, `transactions`, `financial_documents`, `financial_document_line_items`, `financial_document_events`, `journal_entries`, `journal_lines`, `worker_earnings`, `worker_commission_ledger`, `payment_worker_allocations`, `payout_requests`, `refund_requests`, `refund_financial_allocations`, `worker_refund_recovery_ledger`, `maker_checker_approvals`, `reconciliation_runs`, `reconciliation_items`, `expenses` | Double-entry balanced postings (`DR == CR`); immutable commission & refund recovery ledgers; reversible archiving (`mig 20261212000009`); duplicate pending checkout unique indexes (`mig 21`). |
| **HR & Internal Staff** | `departments`, `staff_profiles`, `staff_invitations`, `staff_permission_assignments`, `job_postings`, `job_applications`, `staff_attendance`, `staff_leave_requests`, `staff_schedules`, `staff_tasks`, `internal_announcements`, `admin_workspace_assignments` | `staff_permission_assignments` preserves immutable grant/revoke audit trail (`mig 20261212000002`). |
| **Legal, Releases & Storage** | `legal_policy_documents`, `policy_consent_events`, `app_releases`, `app_release_events`, `webhook_events`, `background_jobs`, `file_metadata` | Append-only SHA-256 `policy_consent_events` (`mig 25`); multi-platform (`android`, `windows`, `linux`, `ios`, `macos`) `app_releases` tracking (`mig 20261213000002`); all PL/pgSQL RPCs verified lint-free (`mig 20261214000001`). |

---

## 4. Storage Architecture (7 Domain Buckets)

- Public Read-Optimized Assets: `system-assets`, `app-releases` (600s signed download tokens via `/api/public/releases/[releaseId]/download` + release artifact storage).
- Private Scoped User & Operational Buckets: `user-profiles` (including `verification-documents` KYC accessible only by 60s audited admin signed URLs), `organization-assets`, `project-files`, `message-attachments`.

---

## 5. Verified Clean-Slate Production State (`mfsrvtvgjrwrwapkmlxg`)

Verified via `node database/scripts/verify-clean-state.mjs` and `supabase/seed.sql` rules (`seed.sql` contains zero fake users):
- `users = 1` (Primary Super Admin `tmarlT1I0EZ0qtFq53vDGPHst1m1`), `admin_profiles = 1`, `system_bootstrap_state.is_completed = true`.
- Reference Taxonomy Preserved: `roles = 12`, `permissions = 48`, `role_permissions = 115`, `branches = 8`, `categories = 6`, `services = 18`, `skills = 24`, `chart_of_accounts = 12`, `document_sequences = 11`, `tax_configurations = 1`, `commission_rules = 1`.
- Operational Tables Purged to `0`: Customers, Workers, Organizations, Service Requests, Projects, Payments, Payouts, Refunds, Disputes, Reviews, Tickets, User Notifications, Delivery Logs.
