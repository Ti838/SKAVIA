# SKAVIA — Feature Completion Matrix

> Every implemented feature is classified strictly against runtime code, database support, and live execution tests (never by UI presence alone).  
> Status taxonomy: **VERIFIED** | **IMPLEMENTED, NOT LIVE-VERIFIED** | **INCOMPLETE** | **BLOCKED** | **NOT APPLICABLE**

| Feature / Domain | Current Status | Evidence & Identified Gaps |
|---|---|---|
| **Authentication (Firebase + OTP + Admin Passkey/Step-Up)** | **VERIFIED** (Core) / **INCOMPLETE** (Sync) | Phone/Email OTP endpoints, Firebase JWKS, WebAuthn Passkeys (`admin-web` Vitest passes); however `AuthRemoteDataSource._syncUserToSupabase()` swallows DB sync failures and `sendEmailOtp` is absent on `AuthController`. |
| **Role Onboarding (`complete_user_onboarding`)** | **VERIFIED** | Live DB smoke test verified `customer`/`worker` onboarding RPC + role assignment; Flutter fallback path on error uses blocked direct `user_roles` insert. |
| **Branches & Service Taxonomy (`8` branches, `6` cats, `18` svcs, `24` skills)** | **VERIFIED** | Live Supabase seeded & verified (`seed.sql`); `Admin` `/api/admin/services` POST lacks DB branch lookup validation. |
| **Customer Requirements & Feed** | **VERIFIED** (Core) / **INCOMPLETE** (Author/Skills) | Requirements CRUD & attachments work via `project-files` + signed URLs; `requirement_skills` is never written and `LiveJobFeedDataSource:166` hardcodes `'SKAVIA Member'`. |
| **AI Requirement Analysis (`analyze-requirement`)** | **VERIFIED** (Edge Auth/CORS) / **INCOMPLETE** (Persistence) | Live Edge Function deployed (`verifyCaller` + rule fallback); AI output is not persisted in PostgreSQL (`requirement_analyses`), and external LLM keys (`GROQ_API_KEY`, etc.) are unconfigured (**fallback verified**). |
| **Rule-Based Specialist Matching** | **INCOMPLETE** | `save_requirement_matches` RPC verified live, but `MatchingController` omits `worker_skills`/`requirement_skills` and scores statically (`95/80`). |
| **Direct Service Booking & 4-Digit Arrival Job OTP** | **VERIFIED** | `service_requests`, auto OTP trigger `fn_assign_service_request_otp`, `get_client_job_otp`, `confirm_cash_on_completion_booking`, and `verify_job_otp_and_release_escrow` verified live. Note: `api/public/portal` duplicates OTP logic outside RPC. |
| **SSLCommerz Checkout & Webhook Settlement (`15%` / `85%`)** | **IMPLEMENTED, NOT LIVE-VERIFIED** (Live Gateway TX) | Session creation & IPN Edge Functions hardened and HTTPS-tested (`401`/`400 TRAN_ID_REQUIRED`); end-to-end live sandbox gateway transaction pending external test checkout session. |
| **Worker Earnings, Ledger & Maker-Checker Payouts/Refunds** | **IMPLEMENTED, NOT LIVE-VERIFIED** | Dual-control refund & payout DB workflows tested via Vitest & SQL; SSLCommerz B2C **automated payout is `UNCONFIGURED`** (manual settlement only); `runReconciliation()` omits branch filter on refunds/payouts. |
| **Team Projects, Tasks & Milestones** | **INCOMPLETE** (UI Errors/Milestones) | `create_project_with_team`, `add_project_team_member`, `review_project_task`, RLS & triggers verified live; Flutter `ProjectDashboardScreen` swallows task DB errors and `_onFundMilestone()` skips milestone DB creation. |
| **Real-Time Chat & Attachments** | **INCOMPLETE** (Critical) | Realtime WSS stream + `message-attachments` signed URLs exist; `sendMessage()` silently fakes success on DB error, `_markRead()` misses incoming stream messages, and Chat RLS lacks booking/project scoping. |
| **Notifications & Push (`FCM`)** | **INCOMPLETE** (Critical) | In-app notifications & local chimes work; `fcm_tokens` is unused, `firebase_messaging` is missing, and no push dispatch Edge Function exists. |
| **Reviews & Reputations** | **INCOMPLETE** (Integrity Gap) | `submit_worker_review` updates `worker_profiles` ratings; missing booking completion verification/uniqueness & `reputations.completed_jobs` remains `0`. |
| **Admin Governance Console (`admin-web`)** | **VERIFIED** (With `branchScoped` Fix Needed) | RBAC/ABAC, audit logs, passkeys, recovery step-up, verification queue, disputes, releases pass Vitest; `assertAuthorized()` `null`-branch bypass must be closed. |
| **Web End-User Portals (`/customer-portal`, `/business-portal`, `/worker-console`)** | **INCOMPLETE / BROKEN** | Currently trapped behind `(portal)` AdminShell & `middleware.ts` public-host 404 block. |
| **App Updates & APK Distribution (`/api/public/app-update`)** | **VERIFIED** | Private `app-releases` bucket (`3` APKs preserved), SHA-256 verification & download route verified. |
