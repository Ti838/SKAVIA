# SKAVIA — Centralized Operations & Audit Telemetry Audit

## 1. Centralized Super Admin Telemetry (`/api/admin/dashboard` & `/reports`)

| Overview Metric / Module | Classification | Observed DB Source & Integrity Check |
|---|---|---|
| Total Customers, Workers, Businesses, Active Bookings, Disputes | **IMPLEMENTED AND VERIFIED** | Real PostgreSQL counts via `/api/admin/dashboard` & `/api/admin/reports`; empty state renders `0` (zero fake numbers). |
| Verified Payments, Refunds, Payouts | **IMPLEMENTED AND VERIFIED** (Manual Payouts) | Queried from `payments`, `refund_requests`, `payout_requests` (`/finance`, `finance-store.ts`). Partial-refund & cash-commission reconciliation bugs identified (`runReconciliation`). |
| Pending Admin Invitations & Security Events | **IMPLEMENTED AND VERIFIED** | Queried from `admin_invitations`, `audit_logs`, `security_incidents`, `admin_login_events`. |
| Total Internal Staff, Departments, Open Support Tickets, Recruitment Status | **NOT IMPLEMENTED** | Corresponding DB tables (`staff_profiles`, `departments`, `support_tickets`, `job_postings`) do not exist. |

## 2. Audit Log Integrity & Coverage (`public.audit_logs`)
- **Immutability (`20261204000011:11-26`):** `trg_audit_logs_immutable` blocks all `UPDATE` and `DELETE` on `audit_logs` (including `service_role`).
- **Actor, Action, Target, Context Covered:** Admin permissions (`admin.*`), invitations (`admin.invitation.*`), passkey/session login/logout/step-up, branch/service/booking/verification/dispute/finance mutations, security settings updates, and access denials (`security.access.denied`).
- **Observed Audit Gaps:**
  1. Missing `branch_id` column on `audit_logs` (`20261204000004:156-165`), preventing branch-scoped audit filtering.
  2. RLS policy `"Audit Logs Access"` (`migration 12:402`) permits `authenticated` SELECT where `user_id = skavia_uid()` instead of `service_role` only.
  3. Unlogged endpoints: `POST /api/admin/releases/upload-session`, `PUT /api/admin/releases/upload-proxy`, `POST /api/admin/releases/inspect`, and sensitive reads (`/api/admin/security/{audit-logs,overview,sessions,settings}`).
  4. Zero staff lifecycle / HR / support-ticket / payment-receipt audit events (modules do not exist).
