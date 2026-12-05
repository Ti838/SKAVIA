# SKAVIA API & Edge Functions Reference

## 1. Supabase Edge Functions (`supabase/functions/`)
1. `analyze-requirement` (`v1`): Authenticates Firebase/Supabase JWT -> extracts `category_name`, `candidate_skills`, `requirement_type`, `urgency`, `extracted_location`, `estimated_budget`, and `clarifying_questions` via LLM or local rule engine.
2. `create-sslcommerz-session` (`v1`): Authenticates caller JWT -> validates `service_request_id` or `milestone_id` ownership in PostgreSQL -> computes authoritative `15%` platform fee -> creates pending `payments` record -> initiates SSLCommerz v4 hosted session.
3. `verify-sslcommerz-ipn` (`v3`): Validates SSLCommerz IPN callback via SSLCommerz Validation API (`val_id`) and executes atomic `complete_payment_transaction` RPC to settle escrow + invoices + commission ledger.
4. `send-push-notification` (`v1`): Authenticates `service_role` or Firebase JWT -> verifies `users.notification_preferences.push_enabled` -> dispatches FCM v1 pushes across active `fcm_tokens` when `FIREBASE_SERVICE_ACCOUNT_JSON` secret is configured (`unconfigured: true` reported honestly otherwise).

## 2. Next.js API Routes (`admin-web/src/app/api/`)
- **Admin Surface (`/api/admin/*`):** Enforces `withAdminRoute`, `assertAuthorized`, strict `targetBranchId` non-null checks for Branch Managers, Step-Up MFA (`skavia_admin_session`), Maker != Checker (`approval_requests`), and immutable `audit_logs` on `admins`, `branches`, `services`, `workers`, `verifications`, `bookings`, `teams`, `disputes`, `finance/{approvals,overview,payouts,reconcile,refunds}`, `releases`, `reports`, `security`, `customers`, `notifications`.
- **Public Surface (`/api/public/*`):** `portal` (non-admin customer/business/worker lookup), `auth/{email,phone,sms}/*`, `invitations/{verify,activate}`, `releases/{latest,check,[id]/download}`, `branches`, `contact`, `health`.
