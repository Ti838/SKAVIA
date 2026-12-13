# SKAVIA Backend API, Edge Functions & RPC Reference (`API.md`)

SKAVIA exposes backend capabilities across three clean layers:
1. **Next.js 15 App Router API Routes** (`admin-web/src/app/api/**`) — Server-side Admin Governance, Public Portal, OTP Auth, NID Submission, and OTA Distribution.
2. **Supabase Edge Functions** (`supabase/functions/**`) — Server-only SSLCommerz checkout, bank-verified IPN settlement, and assistive requirement analysis.
3. **PostgreSQL RPCs** (`20261204000011_functions_and_triggers.sql`) — Atomic state transitions, escrow splits, Job OTP release, wallets, reviews, and team projects.

---

## 1. Authentication & Response Conventions

- **Flutter & Public APIs (`/api/public/user/nid-verification`, Edge Functions):** Require `Authorization: Bearer <Firebase ID Token>` verified via Google JWKS (`https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com`).
- **Admin Web APIs (`/api/admin/**`):** Require signed `HttpOnly` cookie `skavia_admin_session`, matching live `user_sessions` row, active `admin_profiles.permission_version`, compatible portal host surface (`superadmin` vs `admin`), RBAC/ABAC permission check, and valid Step-Up MFA (`step_up_expires_at > NOW()`) for high/critical actions.
- **Error Responses:** Fail closed with `400` (validation), `401` (unauthenticated/expired), `403` (RBAC/ABAC/branch/surface forbidden), `404` (not found), `409` (state conflict), `429` (rate limit), `502` (upstream gateway failure), or `503` (missing server provider config).

---

## 2. Supabase Edge Functions

| Function | Auth | Method | Purpose |
|---|---|---|---|
| `/functions/v1/analyze-requirement` | Firebase/Supabase Bearer JWT | `POST` | AI requirement classification (Groq -> OpenRouter -> HuggingFace) with deterministic rule-based fallback; never invents skills |
| `/functions/v1/create-sslcommerz-session` | Firebase/Supabase Bearer JWT + Ownership check | `POST` | Creates idempotent `Pending` payment row using authoritative server commission rules (15% / 85% / 0%) and initiates SSLCommerz session |
| `/functions/v1/verify-sslcommerz-ipn` | Server validation via SSLCommerz API | `POST` | Validates `val_id`, `store_id`, `tran_id`, `value_a` (`payment_id`), `value_b` (`client_id`), currency `BDT`, and amount before executing `complete_payment_transaction()` |
| `/functions/v1/send-push-notification` | Firebase/Supabase Bearer JWT + Service Role | `POST` | Dispatches Firebase Cloud Messaging (FCM v1) push payloads to registered active user `fcm_tokens` |
| `/functions/v1/sync-firebase-auth` | Firebase RS256 ID Token + Service Role | `POST` | Synchronizes verified Firebase Auth user identity and custom JWT claims with `public.users` and Supabase RLS context |

---

## 3. PostgreSQL RPC Contracts (`public.*`)

### Authentication, Profile & Marketplace
- `complete_user_onboarding(p_role_mode, p_full_name, p_phone, p_location, p_company_name, p_trade_license)` -> `authenticated`
- `record_self_account_lifecycle_event(p_action, p_reason)` -> `authenticated` (`deactivate` / `request_deletion` + audit log)
- `calculate_profile_completion(p_user_id)` -> `authenticated`, `service_role`
- `check_feature_eligibility(p_user_id, p_feature_name)` -> `authenticated`, `service_role`
- `save_requirement_matches(p_requirement_id, p_matches)` -> `authenticated` (requirement owner persists weighted match scores)
- `accept_requirement_bid(p_bid_id)` -> `authenticated` (spawns `service_request` & marks bid accepted)

### Bookings, Job OTP & Refunds
- `confirm_cash_on_completion_booking(p_service_request_id)` -> `authenticated` (moves booking to `CashPending` cleanly under lifecycle trigger)
- `transition_service_request_status(p_service_request_id, p_new_status, p_reason)` -> `authenticated`, `service_role`
- `get_client_job_otp(p_service_request_id)` -> `authenticated` (client owner only)
- `verify_job_otp_and_release_escrow(p_service_request_id, p_otp)` -> `authenticated` (assigned specialist; 5-attempt 15m lockout; releases escrow OR logs 15% Cash commission debt)
- `request_booking_refund(p_service_request_id, p_reason)` -> `authenticated`, `service_role`

### Teams, Projects, Milestones & Reviews
- `create_project_with_team(...)` -> `authenticated`
- `add_project_team_member(p_project_id, p_worker_profile_id, p_role_in_team, p_is_team_leader)` -> `authenticated`
- `submit_task_deliverable(p_task_id, p_submission_notes, p_attachment_url)` -> `authenticated`
- `review_project_task(p_task_id, p_decision, p_revision_notes)` -> `authenticated` (`Verified` / `Completed` / `RevisionRequested`)
- `submit_project_milestone(p_milestone_id, p_notes)` -> `authenticated` (Team Leader)
- `approve_and_release_project_milestone(p_milestone_id)` -> `authenticated` (Project client; releases team split pool)
- `submit_worker_review(p_worker_profile_id, p_rating, p_comment, p_service_request_id, p_project_id)` -> `authenticated`

### Finance & Admin Governance (`service_role` / Authenticated Worker)
- `complete_payment_transaction(...)` -> `service_role` only (atomic settlement, invoice, transaction, escrow split)
- `get_worker_wallet_summary()` / `request_worker_payout(p_amount, p_channel, p_destination_account)` -> `authenticated`
- `admin_review_verification(...)` / `set_team_member_allocations(...)` / `purge_expired_ephemeral_challenges(...)` -> `service_role` only

---

## 4. Next.js API Route Groups

- **Public OTP & Onboarding (`/api/public/auth/{phone,email}/{send,verify}-otp`):** Keyed HMAC-SHA256 OTPs in `user_sessions`, SMS providers (`bulksmsbd`, `sslwireless`, `greenweb`, `webhook`) + SMTP/Resend email delivery, fail-closed `503` if unconfigured.
- **Public Services, Verification & Webhooks (`/api/public/user/nid-verification`, `/api/public/contact`, `/api/public/careers`, `/api/public/payments/callback`, `/api/public/receipts/[id]/pdf`, `/api/public/documents/[id]/pdf`, `/api/public/legal/policies`, `/api/public/webhooks/email`):** KYC NID submission, contact/career intake, SSLCommerz callback verification, cryptographic PDF documents, published legal policies, and email webhook verification.
- **Public App Updates (`/api/public/app-update`, `/api/public/distribution`, `/api/public/releases/[releaseId]/download`):** Version policy resolution & 600s signed APK downloads.
- **Admin Governance (`/api/admin/auth/**`, `/api/admin/admins/**`, `/api/admin/invitations/**`, `/api/admin/security/**`):** Super Admin passkey/step-up/recovery governance, branch manager invitations, sessions, incidents, and audit log viewing.
- **Admin Operations & Finance (`/api/admin/branches/**`, `/api/admin/workers/**`, `/api/admin/customers/**`, `/api/admin/verifications/**`, `/api/admin/bookings/**`, `/api/admin/teams`, `/api/admin/disputes/**`, `/api/admin/finance/**`, `/api/admin/notifications`, `/api/admin/releases/**`):** Branch-scoped directory ops, KYC signed viewing, Maker-Checker refund/payout/commission approvals, broadcasts, and APK staging/publishing.
