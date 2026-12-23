# SKAVIA — Zero-Budget Feature Classification Report

**Date:** 2026-12-23  
**Policy:** Strict Zero-Budget Development Policy (no paid subscriptions, merchant accounts, SMS credits, Play Store/Apple Developer fees, or paid hosting upgrades).

---

## 1. Fully Implemented and Verified for Free

| Surface / Feature | Implementation & Verification Evidence |
|---|---|
| **Public Website (`admin-web` on Vercel Free Tier)** | Live at `https://skavia-bd.vercel.app` (`dpl_BjJwFGrt2UfaXDggv2Utoy3ewKvw`, `0` runtime errors). All 8 branch landing pages (`/branches/home`, `technical`, `agri`, `logi`, `digi`, `biz`, `cons`, `evnt` + `/branches/corp` -> `/branches/biz` HTTP 308), `/pricing`, `/refund-policy`, `/community-guidelines`, `/cookie-policy`, `/services-catalog`, `/sitemap.xml`, `/robots.txt`, `/api/health` verified HTTP 200. |
| **Admin Web Portals (`admin-web`)** | 4 isolated portals (`Super Admin`, `Company Admin`, `Branch Manager`, `Staff/HR`), RBAC/ABAC, WebAuthn Passkeys, Step-Up MFA, Maker-Checker Finance, keyboard-accessible `DataTable`. Auth boundaries verified live (`307` on `/dashboard` & `/super-admin`, `401` on `/api/admin/dashboard`). |
| **Flutter Mobile App (`1.0.1+2`) — Core & All 4 Roles** | `Customer`, `Worker`, `Business`, and `Team Leader` workflows across all 8 branches (`CORP -> BIZ` normalized). `flutter analyze --no-pub lib test` (`0` issues), `flutter test --no-pub` (`260/260` passed), local Android debug APK built (`build\app\outputs\flutter-apk\app-debug.apk`). |
| **Authentication & Session Lifecycle** | Firebase Auth + Supabase JWT bridge, `SessionLifecycleService` with single-flight token refresh and offline-safe states. |
| **Real-Time Multi-Device Presence & Privacy** | `PresenceService`, `PresenceStatusBadge`, 35s heartbeat, 90s stale-session expiry, Supabase migration `20261223000002_user_presence_and_privacy.sql` applied to `mfsrvtvgjrwrwapkmlxg` (`41/41` migrations synced, `supabase db lint --remote` = `0` errors, `anon` `get_user_presence` blocked with `P0001`). |
| **Theme System & Responsive Accessibility** | Light, Dark, and System themes with persistent preferences; Next.js `tsc --noEmit` (`0` errors), `eslint . --max-warnings=0` (`0` warnings), Vitest (`27` files / `130` tests passed), Playwright (`22/22` passed). |
| **Push Notifications (FCM)** | Free Firebase Cloud Messaging integration configured in Flutter mobile app. |
| **Version Control & CI Tooling** | GitHub `origin/main` synced (`e51a7c5f4be96670c55e1b9ce81f5276577e1ec8`), local Supabase JSON backup (`C:\Users\Hp\skavia-backups\pre-presence-20261223\manifest.json`). |

---

## 2. Implemented with Mock / Sandbox Integration

| Feature | Current Free Behavior & Explicit Limitation |
|---|---|
| **Payments, Escrow & 85/15/0 Fee Engine** | Full booking quotation, escrow state machine, wallet ledger, milestone release, and **15% SKAVIA / 85% Worker / 0% Client surcharge** calculation implemented and tested. Runs strictly in sandbox/simulated mode (`SSLCOMMERZ_IS_SANDBOX=true`); **not** processing live commercial BDT transactions. |
| **OTP & SMS Verification** | `/api/public/auth/phone/send-otp` dispatches real Email OTP via configured free-tier SMTP/Resend when available and supports SMS dispatch only when `SMS_PROVIDER` is configured; without paid SMS credits, SMS delivery is simulated/deferred to email or dev OTP testing. |
| **Android Distribution** | Locally compiled debug/dev-signed APK (`app-debug.apk`) for direct sideloading and emulator/local testing. |

---

## 3. Blocked by a Paid External Dependency

| Feature | Paid Dependency Blocking Live Operation |
|---|---|
| **Live Commercial Payments (SSLCommerz / bKash / Nagad)** | Requires paid/approved commercial merchant credentials (`SSLCOMMERZ_STORE_ID`, `SSLCOMMERZ_STORE_PASSWD`, `SSLCOMMERZ_IS_SANDBOX=false`). |
| **Live Carrier SMS Delivery in Bangladesh** | Requires purchasing SMS credits and activating a commercial `SMS_PROVIDER` account. |
| **Google Play Store Public Release** | Requires a paid Google Play Console developer registration and production release keystore management. |
| **iOS App Store / `.ipa` Distribution** | Requires a paid Apple Developer Program membership and macOS/Xcode signing infrastructure. |
| **Vercel Region Relocation (`sin1`/`bom1`) & Paid Analytics** | Existing `iad1` free hosting is preserved; region/plan changes and paid analytics add-ons are avoided to prevent unexpected charges. |

---

## 4. Not Implemented

| Item | Notes |
|---|---|
| **Physical Hardware Device Verification** | No physical Android/iOS device was attached in this workspace; sideloading `app-debug.apk` on a physical Android device remains unexecuted (see [PHYSICAL_DEVICE_TEST_CHECKLIST.md](file:///d:/SKAVIA/docs/audit/PHYSICAL_DEVICE_TEST_CHECKLIST.md)). |
| **Automated iOS Build & Runtime Execution** | Windows host cannot run Xcode/`xcodebuild` to compile or test iOS binaries. |