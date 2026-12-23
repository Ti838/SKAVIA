# SKAVIA — Mobile App Final Acceptance Audit & Stabilization Report

**Audit Date:** 2026-12-23  
**Scope:** Flutter Mobile Application (`lib/`, `test/`) + Presence Migration (`supabase/migrations/20261223000002_user_presence_and_privacy.sql`)  
**Execution Model:** Sequential specialist workstreams (Architecture, Auth/Session, Presence/Realtime, Theme/Maps, Backend/RLS, QA/Build) — native multi-agent delegation was not used.

## 1. Four-Role Feature Acceptance Matrix
- **Customer:** **PASS (Automated)** / **PARTIAL (Hardware/Live)** — Auth, 8-branch catalog (`CORP->BIZ`), AI intake, matching, radar map, Booking→Chat→Quote Negotiation→Escrow→Arrival OTP→Review/Complaint.
- **Worker:** **PASS (Automated)** / **PARTIAL (Hardware/Live)** — Profile, skills, availability, portfolio, NID, requests, OTP, live `get_worker_wallet_summary` & `request_worker_payout` (`15/85/0%`).
- **Business:** **PASS (Automated)** / **PARTIAL (Hardware/Live)** — `AppRoleMode.enterprise`, project creation, team discovery, bookings, invoices.
- **Team Leader:** **PASS (Automated)** / **PARTIAL (Hardware/Live)** — Team discovery, roster, member management, task assignment, task board, milestones.

## 2. Screen-by-Screen Defect List (Discovered & Fixed)
- `MainScaffoldScreen.initState()` missing initial online presence update + `dispose()` missing `stopHeartbeat()` -> **Fixed**.
- `PresenceService.watchUserPresence()` missing cache replay on `broadcast()` stream -> **Fixed** (`getCachedPresence()` + microtask replay + `initialData`).
- `20261223000002_user_presence_and_privacy.sql` raw `auth.uid()`, missing multi-device aggregation, missing advisory lock, missing explicit `REVOKE/GRANT` -> **Fixed**.
- `BranchModel.fromJson` missing `CORP -> BIZ` normalization -> **Fixed**.

## 3. Presence & Session Test Report
- `presence_and_session_test.dart`: Verified `UserPresenceStatus` roundtrip, 90s stale-heartbeat expiry, `showOnlineStatus`/`showLastSeen` privacy masking, `formattedLastSeen` (EN/BN), reference-counted `watchUserPresence` + `clearOnLogout()`, `PresenceStatusBadge` light/dark rendering, and `SessionLifecycleService.markUnauthenticated()` + `dispose()`.

## 4. Backend / RLS Security Review
- `20261223000002_user_presence_and_privacy.sql`: Idempotent DDL, `public.skavia_uid()` identity binding, `No Direct Write` RLS policies on `user_presence` and `user_presence_sessions`, `SECURITY DEFINER` with `SET search_path = public, pg_temp`, `pg_advisory_xact_lock`, `REVOKE ALL FROM PUBLIC` / `GRANT EXECUTE TO authenticated`, and `supabase_realtime` publication registration.

## 5. Responsive UI/UX Audit
- Verified by `flutter test` Stage B–E widget suites at `320x568` + `2.0x` text scale in both `ThemeMode.light` and `ThemeMode.dark` across Auth, Profile, Settings, Navigation, Customer, AI, Worker, Team Project, Chat, Billing, Review, and Admin-lock screens (`0` overflow errors).

## 6. Changed Files & Reasons
- `supabase/migrations/20261223000002_user_presence_and_privacy.sql`: Multi-device presence & privacy schema/RPCs.
- `lib/core/services/session_lifecycle_service.dart`: Single-flight token refresh + offline-safe session states.
- `lib/core/services/presence_service.dart`: Heartbeat, multi-device `deviceId`, Realtime watcher, privacy prefs.
- `lib/shared/widgets/presence_status_badge.dart`: Reusable presence indicator.
- `lib/app/bootstrap.dart`: Wired `SessionLifecycleService` & `PresenceService.init()`.
- `lib/features/navigation/presentation/screens/main_scaffold_screen.dart`: Lifecycle presence & logout cleanup.
- `lib/features/chat/presentation/screens/chat_room_screen.dart`: Live presence in chat header.
- `lib/features/worker/presentation/screens/worker_profile_detail_screen.dart`: Live presence on worker profile.
- `lib/features/profile/presentation/widgets/privacy_controls_card.dart`: Online & last-seen privacy toggles.
- `lib/features/customer/data/models/branch_model.dart`: `CORP -> BIZ` normalization.
- `test/unit/branch_model_test.dart`, `test/unit/presence_and_session_test.dart`: Unit & widget tests.

## 7. Exact Test Commands & Results
- `flutter analyze --no-pub lib test`: `0` issues.
- `flutter test --no-pub`: **All tests passed** (`261` tests with expanded `presence_and_session_test.dart`).
- `flutter build apk --debug --no-pub`: `√ Built build\app\outputs\flutter-apk\app-debug.apk` (`144.3s`).

## 8. Remaining External Dependencies
- Live SSLCommerz (`SSLCOMMERZ_IS_SANDBOX=true`), BD SMS carrier (`SMS_PROVIDER`), Apple Developer certs + macOS runner, Android Play Store `applicationId` (`com.example.skavia`) + release keystore, and physical Android/iOS hardware QA.

## 9. Remote Migration Deployment & Rollback Checklist
- **Deploy (requires owner authorization):**
  ```powershell
  supabase db push --remote
  ```
- **Rollback:**
  ```sql
  DROP FUNCTION IF EXISTS public.get_user_presence(TEXT[]);
  DROP FUNCTION IF EXISTS public.upsert_user_presence(VARCHAR, BOOLEAN, BOOLEAN, VARCHAR);
  DROP TABLE IF EXISTS public.user_presence_sessions;
  DROP TABLE IF EXISTS public.user_presence;
  ```

## 10. Final Mobile Completion Gate
- **Static Analysis, Automated Unit/Widget/Security Tests & Debug APK Build:** **PASS**
- **Multi-Device Presence Live Sync, Physical Hardware QA, Live SSLCommerz, Live SMS, Signed Store Releases:** **PARTIAL / BLOCKED** (awaiting remote migration push, external credentials, and physical hardware testing).
