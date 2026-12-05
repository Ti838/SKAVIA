# SKAVIA End-to-End Business Workflows (`WORKFLOWS.md`)

Traces how frontend requests traverse authentication, validation, Storage, RPCs, Edge Functions, and notifications.

---

## 1. Registration, OTP Verification & Onboarding

1. User enters phone (`+8801...`) or email -> client calls `POST /api/public/auth/{phone,email}/send-otp`.
2. Next.js creates an HMAC-hashed 6-digit challenge in `user_sessions` (`app_scope = 'phone_otp' | 'email_otp'`, 5-minute TTL, rate-limited per identity & IP) and dispatches real SMS/Email.
3. User submits code to `verify-otp` -> Next.js returns HMAC-derived Firebase Email/Password bridge credentials -> Flutter signs into Firebase Auth.
4. New user chooses role (`Customer`, `Worker`, or `Business`) -> Flutter invokes `complete_user_onboarding(...)`, atomically populating `users`, `user_roles`, and `customer_profiles` / `organization_profiles` / `worker_profiles`. Never assigns admin roles.

---

## 2. Requirement Creation, Rule-Based Matching & Manual Fallback

1. Customer/Business enters free-text need -> optional assistive classification calls Edge Function `/functions/v1/analyze-requirement` (AI extracts category/skills/urgency with deterministic fallback, never fabricating qualifications).
2. Client saves `requirements` + `requirement_skills` and optionally uploads attachments (`project-files`).
3. Matching computes weighted deterministic scores (skill match, location proximity, rating, rate, experience) from real `worker_profiles` + `worker_skills` and persists via `save_requirement_matches(...)`.
4. User can always bypass or supplement matching via manual browsing (`CategoryCatalogScreen` / `marketplace_public_profiles`).
5. Workers may also place competitive bids (`post_bids`); accepting a bid runs `accept_requirement_bid(...)` to spawn a `service_request`.

---

## 3. Single Booking, Payment / Cash & 4-Digit Job OTP Handshake

1. **Booking Creation & OTP Seed:** Creating a `service_requests` row fires `trg_assign_service_request_otp`, storing a 4-digit OTP in private `service_request_otps` (and hash on `service_requests.otp_hash`) and notifying the specialist.
2. **Payment Selection:**
   - **SSLCommerz:** Client calls Edge Function `create-sslcommerz-session` -> inserts `Pending` row in `payments` (15% `skavia_fee` / 85% `worker_amount` / 0% customer surcharge) -> gateway redirect hits `/api/public/payments/callback` -> `verify-sslcommerz-ipn` verifies against SSLCommerz validation API (`store_id`, `tran_id`, `val_id`, `amount`, `value_b`) -> calls `complete_payment_transaction()` (`service_requests.payment_status = 'EscrowHeld'`, `worker_earnings.status = 'Pending'`).
   - **Cash-on-Completion:** Client calls RPC `confirm_cash_on_completion_booking()` (`payment_status = 'CashPending'`).
3. **Lifecycle Transitions:** Specialist accepts/declines/starts work via `transition_service_request_status()`; cancellations before `In Progress` auto-file an idempotent row in `refund_requests`.
4. **Completion & Settlement:** Customer views their 4-digit code via `get_client_job_otp()`. Specialist submits it to `verify_job_otp_and_release_escrow()`:
   - **Online Escrow:** Releases `worker_earnings` from `'Pending'` -> `'Available'`.
   - **Cash-on-Completion:** Logs immutable 15% commission debt (`CASH_COMMISSION_DUE`) into `worker_commission_ledger`, automatically offset on future online payouts via `get_worker_wallet_summary()` and `request_worker_payout()`.
5. **Reputation:** Client submits rating via `submit_worker_review()`, atomically updating `reviews`, `worker_profiles` averages, and `reputations`.

---

## 4. Complex Projects, Teams, Deliverables & Milestones

1. Client calls `create_project_with_team()` -> adds specialists & assigns Team Leader via `add_project_team_member()`.
2. Admin Web configures 100% worker pool allocations via `set_team_member_allocations()`.
3. Workers submit task deliverables (`submit_task_deliverable()`) uploaded to `project-files/{project_id}/deliverables/`; Team Leader/Client verifies or requests revisions via `review_project_task()`.
4. Milestones funded into escrow via SSLCommerz (`complete_payment_transaction` splits `worker_pool_bdt` into `worker_earnings` rows matching team allocations) are submitted by Team Leader (`submit_project_milestone()`) and released to `'Available'` by client sign-off (`approve_and_release_project_milestone()`).

---

## 5. Worker KYC Verification & Admin Maker-Checker Governance

1. Worker uploads NID/certificates (`user-profiles/{user_id}/verification-documents/`) and inserts `verifications` (`Pending`) or submits via `/api/public/user/nid-verification`.
2. Branch Manager / Company Admin inspects signed 60s document URL (`GET /api/admin/verifications/[id]/document` — logged to `audit_logs`) and executes `POST /api/admin/verifications/[id]/decision` -> runs `admin_review_verification()` RPC.
3. Refunds, payouts, and commission-rate edits require a Maker submission and a distinct Checker (`checker_user_id <> maker_user_id`) with active 10-minute Step-Up MFA.
