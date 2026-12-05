# SKAVIA — End-to-End Integration Audit

## 1. Domain Flow Verification Matrix (`UI -> State -> Repo/API -> DB/Storage -> UI`)

| Domain | Verified Path | Broken / Incomplete Segment |
|---|---|---|
| **Auth & Onboarding** | `AuthRemoteDataSource` + `complete_user_onboarding` RPC | `_syncUserToSupabase():246-248` swallows DB sync failure silently; `AuthController` lacks `sendEmailOtp` exposure. |
| **Requirements & Catalog** | `branches`, `categories`, `services`, `skills`, `requirements`, `project-files` | `LiveJobFeedDataSource:166` hardcodes `'SKAVIA Member'`; `requirement_skills` & `requirement_analyses` not populated. |
| **Matching** | `MatchingController` -> `MatchingScoringEngine` -> `save_requirement_matches` | Never queries `worker_skills` or `requirement_skills` (`skillScore` hardcoded `95`/`80`). |
| **Bookings & Job OTP** | `service_requests`, `post_bids`, `accept_requirement_bid`, `get_client_job_otp`, `confirm_cash_on_completion_booking`, `verify_job_otp_and_release_escrow` | Next.js `/api/public/portal` OTP handler duplicates completion directly instead of invoking unified RPC; `WorkerConsoleScreen.tsx:89` hardcodes `'Dhaka'`. |
| **Payments & Payouts** | `create-sslcommerz-session` -> `GatewayWebViewScreen` -> `verify-sslcommerz-ipn` -> `complete_payment_transaction` | Live gateway TX not yet run in Stage 9; `SimulatedCheckoutScreen` misnamed; `payout-adapter.ts` manual only (mark automated payouts explicitly `UNCONFIGURED`). |
| **Projects, Teams & Milestones** | `create_project_with_team`, `add_project_team_member`, `tasks`, `review_project_task`, `project_milestones` | `ProjectDashboardScreen` swallows task create/toggle DB errors silently; `_onFundMilestone` skips milestone DB row creation; `ProjectShowcaseScreen` hardcodes `progress = 0.0`. |
| **Real-Time Chat** | Realtime `.stream()` + `message-attachments` signed URLs | `sendMessage()` catches DB errors and returns local mock success; `getOrCreateConversation()` skips DB for `client_*`; `_markRead()` misses incoming messages. |
| **Push Notifications** | `notifications` / `user_notifications` + local audio chimes | `fcm_tokens` (`0` usage), `firebase_messaging` missing, no push Edge Function, `notification_preferences` unchecked. |
| **Domains & Brand Integration** | `https://skavia-bd.vercel.app` & `timonbiswas33@gmail.com` verified | Unowned `.com`/`.app` URLs, placeholder `@skavia.com` emails, conflicting `90/10` fee copy, `CORP` 9-branch copy, and unverified warranty/contact claims present in UI. |
