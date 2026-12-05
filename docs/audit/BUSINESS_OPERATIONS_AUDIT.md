# SKAVIA — Master Business Operations Audit

**Audit Type:** Strictly Read-Only Codebase & Live Configuration Verification (`D:\SKAVIA`)
**Date:** 2026-12-05

## 1. Executive Operational Readiness Summary

| Operational Pillar | Classification | Summary of Observed Reality |
|---|---|---|
| **1. Customer Helpline & Support Management** | **PARTIALLY IMPLEMENTED** | Only basic `complaints`, `disputes`, and write-only `contact_inquiries` exist. Phantom `support_tickets` / `ticket_messages` constants exist in `database_tables.dart:63-64` with **zero DB tables**. Phone helpline is **NOT CONFIGURED** (`app_constants.dart:7`), yet `release-validator.ts:322-323` hardcodes `'16524'` / `'support@skavia.com'` when a release exists. |
| **2. Payment Receipts & Financial Documentation** | **PARTIALLY IMPLEMENTED** | Server-side `invoices` exist (`complete_payment_transaction`), 85/15/0% split & Cash-on-Completion ledger work, and mobile generates local PDFs (`PdfInvoiceGenerator`). **No separate `payment_receipts` entity**, no receipt/refund emails, no credit notes, `invoices.pdf_url` is always `null`, `CustomerPortalScreen.tsx` generates `.txt` from booking rows, and `runReconciliation` has a partial-refund variance bug. |
| **3. Temporary Admin Invitation by Email** | **PARTIALLY IMPLEMENTED** | Strong 256-bit `randomBytes(32)` + `sha256` token hashing, expiry, revocation, email matching, and audit logging exist (`admin_invitations`, `/admins`, `/activate`). Critical gaps: non-atomic single-use TOCTOU (`SetupInProgress`), `PendingApproval` hydration bug, no duplicate-email guard, `assigned_branch_ids` unchecked at creation, and email providers currently unconfigured in checked Supabase secrets/local workspace. |
| **4. Internal Staff Recruitment & HR** | **NOT IMPLEMENTED** | Zero DB tables, APIs, or UI for staff recruitment, job posts, candidates, resumes, interviews, offers, employee profiles, attendance, leave, schedules, announcements, payroll, or offboarding. |
| **5. Employee Onboarding & Access Control** | **NOT IMPLEMENTED** (Staff) / **PARTIAL** (Admins) | Marketplace `worker_profiles` & admin IAM `admin_profiles` exist, but zero internal staff entities/roles exist. Multiple `/api/admin/**` cross-branch IDORs, `user_sessions` RLS bypass, and `public.is_skavia_admin()` missing DB function bug were identified. |
| **6. Admin & Staff Activity Auditing** | **PARTIALLY IMPLEMENTED** | Immutable `audit_logs` (`trg_audit_logs_immutable`) & `admin_login_events` capture admin mutations, but lack `branch_id`, omit release upload/inspect & sensitive read logs, and expose an admin's own rows via RLS `authenticated` SELECT. |
| **7. Operational Notifications & Email** | **PARTIALLY IMPLEMENTED** | Only SMTP (`nodemailer`) & `Resend` HTTP `fetch` exist (`Brevo` is **NOT INTEGRATED**). Only 3 email templates and 1 client FCM trigger exist; 10+ operational lifecycles send neither email nor push; `FIREBASE_SERVICE_ACCOUNT_JSON` and email keys are not set in Supabase secrets. |
| **8. Branch & Department Management** | **PARTIALLY IMPLEMENTED** | 8 marketplace specialization branches (`branches`) exist (`HOME`, `TECH`, `AGRI`, `LOGI`, `DIGI`, `BIZ`, `CONS`, `EVNT`), **not** internal HR/corporate departments (`HR`, `Finance`, `Support`, `Operations`). |

## 2. Explicit 15-Question Audit Verdict Index
1. **Is the helpline actually working?** **PARTIAL / NO** — Telephone helpline is `NOT CONFIGURED` (`''`, except contradictory fallback `'16524'` in `release-validator.ts:322`); live support chat does not exist; contact form writes to `contact_inquiries` with no admin inbox/alert; only `mailto:` (`timonbiswas33@gmail.com`), static FAQ, and one-way complaints exist.
2. **Can customers create and track support tickets?** **PARTIAL** — Can submit `complaints` (`category`, `description`) and view status badge in history (`SubmitComplaintScreen`), but **no ticket ID display, no file attachments, no replies/messages, no reopen, and no 6-stage lifecycle**.
3. **Can support staff manage complaints?** **PARTIAL** — Admin Web `/disputes` allows Company/Super Admins to view auto-promoted disputes and resolve/dismiss them (`resolveDispute` with Step-Up + audit log). **Missing:** assignment/reassignment, priority, search/filter UI, standalone internal notes, customer replies, escalation, SLA tracking, and `contact_inquiries` management.
4. **Does genuine payment automatically produce a valid receipt?** **NO (Invoice Only)** — `verify-sslcommerz-ipn` + `complete_payment_transaction` produce a unique `public.invoices` row (`INV-YYYYMM-...`), **not** a separate payment receipt (`payment_receipts`).
5. **Can customers download receipts?** **PARTIAL** — Mobile `InvoiceScreen` generates a local PDF (`PdfInvoiceGenerator`) labeled `"SKAVIA OFFICIAL INVOICE"` / `"Escrow Protected Service Receipt"`, **not supported on Flutter Web**; Admin Web `CustomerPortalScreen.tsx` generates only a client-side `.txt` summary (even for `Cancelled` bookings) with no PDF.
6. **Can admins invite other admins using expiring email links?** **PARTIAL** — Backend & UI implemented (`admin_invitations`, `/api/admin/invitations`, `/activate`, `AdminInvitePanel`), **BLOCKED** for automated email sending when `SMTP_*` / `RESEND_API_KEY` are unconfigured on server.
7. **Is the invitation token secure and single-use?** **PARTIAL** — 256-bit `randomBytes(32)` + `sha256` stored in `token_hash UNIQUE` is strong, **but** single-use activation lacks atomic DB CAS/locking (`SetupInProgress` TOCTOU) and `PendingApproval` hydration has an expiry bug.
8. **Can Super Admin revoke invitations?** **IMPLEMENTED AND VERIFIED** (`POST /api/admin/invitations/[id]` `action: 'revoke'`, `/api/public/invitations/{verify,activate}` return HTTP `410 INVITATION_REVOKED`).
9. **Is internal staff recruitment implemented?** **NOT IMPLEMENTED**.
10. **Is employee onboarding implemented?** **NOT IMPLEMENTED** (only admin invitation activation & marketplace worker/customer onboarding exist).
11. **Are staff permissions enforced?** **NOT IMPLEMENTED** for internal staff (no staff role/tables); **PARTIALLY IMPLEMENTED** for admins (`Super Admin`, `Company Admin`, `Branch Manager` have several IDOR, branch-truncation, and `user_sessions` RLS gaps).
12. **Are attendance and leave management available?** **NOT IMPLEMENTED**.
13. **Are email and notification providers configured?** **NOT CONFIGURED / PARTIAL** — Code integrates SMTP (`nodemailer`) & Resend HTTP (`fetch`); **Brevo is NOT integrated**; Supabase remote secrets show neither `FIREBASE_SERVICE_ACCOUNT_JSON`, `RESEND_API_KEY`, nor `SMTP_*` set (`local .env` / `admin-web/.env.local` absent in workspace; Vercel runtime vars uninspected).
14. **Which operational features are missing?** Dedicated Helpline/Support Ticketing (`support_tickets`/`ticket_messages`/attachments/SLA), Standalone Payment Receipts & Refund Credit Notes, Brevo integration & Event-driven Notification/Email automation, Full Staff Recruitment/HR/Departments/Attendance/Leave/Payroll, Dedicated Portal URLs (`/customer`, `/worker`, `/team-leader`, `/super-admin`, `/company-admin`, `/branch-manager`, `/staff`, `/hr`, `/support`, `/system-admin`), plus security fixes (`is_skavia_admin()`, `user_sessions` RLS, cross-branch IDORs).
15. **What must be built to make the platform operational?** Prioritized in [OPERATIONS_REMEDIATION_PLAN.md](file:///D:/SKAVIA/docs/audit/OPERATIONS_REMEDIATION_PLAN.md).

## 3. Detailed Feature Reports Index
- [HELPLINE_AND_SUPPORT_AUDIT.md](file:///D:/SKAVIA/docs/audit/HELPLINE_AND_SUPPORT_AUDIT.md)
- [PAYMENT_RECEIPT_AUDIT.md](file:///D:/SKAVIA/docs/audit/PAYMENT_RECEIPT_AUDIT.md)
- [ADMIN_INVITATION_SECURITY_AUDIT.md](file:///D:/SKAVIA/docs/audit/ADMIN_INVITATION_SECURITY_AUDIT.md)
- [STAFF_RECRUITMENT_AND_HR_AUDIT.md](file:///D:/SKAVIA/docs/audit/STAFF_RECRUITMENT_AND_HR_AUDIT.md)
- [STAFF_PERMISSION_MATRIX.md](file:///D:/SKAVIA/docs/audit/STAFF_PERMISSION_MATRIX.md)
- [OPERATIONS_REMEDIATION_PLAN.md](file:///D:/SKAVIA/docs/audit/OPERATIONS_REMEDIATION_PLAN.md)
- [PORTAL_URL_AND_ACCESS_MATRIX.md](file:///D:/SKAVIA/docs/audit/PORTAL_URL_AND_ACCESS_MATRIX.md)
- [AUTHENTICATION_SECURITY_AUDIT.md](file:///D:/SKAVIA/docs/audit/AUTHENTICATION_SECURITY_AUDIT.md)
- [EMAIL_INFRASTRUCTURE_AUDIT.md](file:///D:/SKAVIA/docs/audit/EMAIL_INFRASTRUCTURE_AUDIT.md)
