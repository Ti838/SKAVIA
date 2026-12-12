# SKAVIA Feature Completion Matrix

> Local source review updated 2026-12-09. This matrix describes repository code and local checks only. No production deployment, live database, payment gateway, SMS, email, or push delivery was performed in this review.
>
> Statuses: **IMPLEMENTED IN SOURCE** | **PARTIAL** | **BLOCKED ON POLICY** | **NOT LIVE-VERIFIED**

| Feature / Domain | Current Status | Evidence and remaining work |
|---|---|---|
| Authentication (Firebase, OTP, Admin Passkey/Step-Up) | **IMPLEMENTED IN SOURCE** / **NOT LIVE-VERIFIED** | Firebase authentication and email/phone OTP flows, Firebase-to-Supabase identity sync, and admin passkey/step-up flows are present. Unconfigured SMS is reported as unavailable; OTP succeeds only if SMS or configured email delivery succeeds. Provider delivery and real account handshakes were not exercised. |
| Role onboarding (`complete_user_onboarding`) | **IMPLEMENTED IN SOURCE** / **NOT LIVE-VERIFIED** | Trusted onboarding assigns the database role and profile; the Flutter path preserves Business Client vs Organization subtype and fails closed before local mode/navigation if server onboarding fails. Live RPC behavior was not exercised. |
| Branches and service taxonomy | **IMPLEMENTED IN SOURCE** / **NOT LIVE-VERIFIED** | Reference seed data, branch-aware service configuration, and administrative catalog APIs are in the repository. This review did not inspect or change a live database. |
| Customer requirements and specialist matching | **IMPLEMENTED IN SOURCE** / **NOT LIVE-VERIFIED** | Requirement capture, file handling, skill-aware matching, and server-side match persistence are present. Live storage permissions and matching quality were not exercised. |
| AI requirement analysis | **PARTIAL** / **NOT LIVE-VERIFIED** | The analysis Edge Function and fallback path are present. Successful external model calls depend on configured provider credentials and were not exercised. |
| Direct service booking and job OTP | **IMPLEMENTED IN SOURCE** / **NOT LIVE-VERIFIED** | Web worker completion now calls the shared atomic OTP RPC; a database guard limits completion to accepted/in-progress jobs with verified OTP. Live delivery and end-to-end booking were not exercised. |
| SSLCommerz checkout and settlement | **IMPLEMENTED IN SOURCE** / **NOT LIVE-VERIFIED** | Server-side checkout and IPN settlement are present. The production callback now matches the validated gateway amount to the server-created payment before settlement. Project checkout requires a specific milestone; payment rows snapshot the approved rate. No live gateway transaction was performed. |
| Partial refunds and earnings offsets | **SOURCE UPDATE PENDING DATABASE DEPLOY** / **NOT LIVE-VERIFIED** | The new migration applies the approved refund amount proportionally to the worker/platform shares stored on that payment; 15%/85% remains the default. Existing paid worker share is recoverable from future verified earnings only. Refund IDs and cumulative over-refunds are guarded. The custom-rate migration is not yet deployed, and no gateway refund was tested. |
| Worker earnings, ledger, payouts and disputes | **IMPLEMENTED IN SOURCE** / **NOT LIVE-VERIFIED** | Earnings ledger and dual-control payout/refund workflows are present. Automated external payout settlement depends on provider setup; no real disbursement was performed. |
| Team projects, tasks and milestones | **IMPLEMENTED IN SOURCE** / **NOT LIVE-VERIFIED** | Project/team RPCs, milestone workflows, and milestone checkout are present. Migration 22's assignment-table creation now precedes its backfill inserts. SQL migrations were reviewed statically; no local PostgreSQL or live database execution was available. |
| Real-time chat and attachments | **IMPLEMENTED IN SOURCE** / **NOT LIVE-VERIFIED** | Realtime messaging, attachment storage, surfaced send errors, and participant/project scoping are present. Live Realtime and Storage behavior were not exercised. |
| Notifications and push (FCM) | **IMPLEMENTED IN SOURCE** / **NOT LIVE-VERIFIED** | FCM token lifecycle and push dispatch Edge Function are present. Actual device delivery depends on Firebase configuration and was not exercised. |
| Reviews and reputation | **IMPLEMENTED IN SOURCE** / **NOT LIVE-VERIFIED** | Mobile submission uses the verified backend RPC only and does not invent a five-star rating when data is missing. The database checks the authenticated client, completed booking/project, assigned team member, and exact review target; unique indexes block duplicates and the review plus reputation aggregate update commit atomically. Migration preflight stops for historical duplicate reviews that require reconciliation. Live database behavior remains unverified. |
| Admin governance console | **IMPLEMENTED IN SOURCE** | Super Admin invitation and recovery controls, staff governance, workspace assignments, RBAC/ABAC, audit logging, and branch isolation are implemented. Local admin web checks pass: 20 test files / 96 tests, TypeScript typecheck, and ESLint. |
| Public web routes and portals | **IMPLEMENTED IN SOURCE** / **NOT LIVE-VERIFIED** | Public marketing routes/forms and customer, business, worker, and team-leader portal screens/API paths are present, with backend errors surfaced instead of fake empty success states. Hostname routing and real-account portal behavior require deployment-level verification. |
| App updates and APK distribution | **IMPLEMENTED IN SOURCE** / **NOT LIVE-VERIFIED** | Release metadata, package/signature checks, and protected download paths are present. Live bucket contents and device installation were not checked. |

## Local verification in this review

- Admin web: `npm test` passed (20 files, 96 tests).
- Admin web: TypeScript typecheck passed.
- Admin web: ESLint passed.
- Admin web: Next.js production build passed.
- SQL and Edge Function runtime validation remain outstanding because PostgreSQL/`psql` and Deno are unavailable in this environment.
- Flutter: targeted Dart analysis passed for the two changed worker earnings UI files. Full-project analysis and Flutter widget tests were not completed in this review.
