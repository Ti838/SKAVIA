# SKAVIA — Security Findings & Remediation Status

**Audit Scope:** Flutter Mobile (`D:\SKAVIA\lib`), Admin Web (`D:\SKAVIA\admin-web\src`), Supabase SQL (`supabase/migrations`), Supabase Edge Functions (`supabase/functions`), Android Manifest/Gradle, and Public GitHub Repository (`Ti838/SKAVIA`).

## 1. Remediated Findings (Applied & Verified in Phase E/F)
1. **SEC-F01 (Critical — `verify-sslcommerz-ipn/index.ts`):**
   - *Before:* `FAILED`/`CANCELLED` IPN status transitions updated `payments.status` using only `payment_id` + `tran_id` without checking `verify_sign`, internal `service_role` Bearer token, or SSLCommerz Transaction Query API. Error responses leaked `err.message` / SQL details.
   - *After:* Added pure RFC-1321 MD5 `verifySslCommerzSignature(rawFields, storePasswd)`, constant-time `timingSafeEqualString` Bearer check (`Authorization: Bearer <SUPABASE_SERVICE_ROLE_KEY>`), gateway fallback check via `merchantTransIDvalidationAPI.php`, isolate IP rate-limiting, and sanitized 500 JSON responses. Deployed live (`v5`).
2. **SEC-F02 (High — `supabase/functions/{create-sslcommerz-session,send-push-notification,analyze-requirement}/index.ts`):**
   - *Before:* Personal email/placeholder phone fallback (`timonbiswas33@gmail.com`, `01700000000`) in SSLCommerz customer payload; non-constant-time `token === serviceRoleKey` check in `send-push-notification`; unhandled error `.message` exposure; missing per-caller isolate rate limits.
   - *After:* Enforced profile phone/email check before online checkout with non-personal noreply fallback, constant-time token comparison, per-caller rate limiters, and sanitized error JSON.
3. **SEC-F03 (High — Chat & Review RLS / RPCs in `supabase/migrations/20261205000018_chat_scoping_and_review_integrity.sql`):**
   - *Before:* Migration 17 `can_users_converse()` permitted initiating conversations whenever either user appeared in `worker_profiles`; `conversations` lacked immutable participant/scope column update protection; `submit_worker_review()` and `"Reviews Authenticated Insert"` omitted `p.status = 'Completed'` for project reviews and duplicate check when both link IDs were null.
   - *After:* Migration 18 restricts `can_users_converse()` to active booking/bid/match/project/existing-thread participants, installs `trg_conversations_immutable_fields`, and enforces `p.status = 'Completed'` + unlinked duplicate guard. Pushed live (`20261205000018`).
4. **SEC-F04 (High — `admin-web/src/app/api/public/user/nid-verification/route.ts` & Phone/Email Auth Bridges):**
   - *Before:* `sanitizeAttachmentRef` rejected `user-profiles/<uid>/...` paths used by mobile storage uploads (triggering a client-side `users.update` bypass in `NidVerificationRemoteDataSource`); `phone/verify-otp` checked email collision only on mobile; `email/verify-otp` overwrote `'verified'`/`'pending'` KYC `verification_status` with `'email_verified'`.
   - *After:* `sanitizeAttachmentRef(raw, verified.uid)` permits strictly caller-owned `user-profiles/${verified.uid}/...` paths alongside legacy `verifications/` / `documents/` / HTTPS refs; `NidVerificationRemoteDataSource.submitVerification` removes the silent partial `users.update` bypass; `phone/verify-otp` returns `409` server-side when email/Google-linked account detected; `email/verify-otp` preserves `'verified'`/`'pending'`/`'submitted'` statuses.
5. **SEC-F05 (High — `admin-web` Error Sanitization & Fallback Contact Hygiene):**
   - Removed raw `error.message` reflection in `withAdminRoute` (`guard.ts`) 500 responses and `GET /api/public/portal` 401 errors; removed `timonbiswas33@gmail.com` fallback from `env.ts` (`smtpFrom`) and `email.ts` (`RESEND_FROM`) and replaced `security@skavia.com` in `admin-web/.env.example` with `security@skavia.example`.
6. **SEC-F06 (High — Android Release Signing & Cleartext Policy):**
   - `android/app/build.gradle.kts` now throws `GradleException` if any `*Release*` task runs without `release` signing config (removing silent debug-keystore fallback for release builds); `AndroidManifest.xml` sets `android:usesCleartextTraffic="false"`.

## 2. Open Risks & Architectural Constraints
1. **SEC-OPEN-01 (Resolved for Supabase — `admin-web` Vercel Deploy Pending):** Migration `18` and all 4 Edge Functions are live-deployed on `mfsrvtvgjrwrwapkmlxg`; updated `admin-web` (`https://skavia-bd.vercel.app`) awaits owner deployment approval.
2. **SEC-OPEN-02 (High — Historical Git Secrets & `.gitleaksignore`):** `.gitleaksignore` masks committed fingerprints in `lib/app/config/app_config.dart:52` and `admin-web/.env.example:27`. Requires secret rotation and repository history assessment by owner `@Ti838`.
3. **SEC-OPEN-03 (High — Unprotected `main` Branch on Public Repo):** `Ti838/SKAVIA` has `main` branch protection unset (`HTTP 404` / `[]` rulesets).
4. **SEC-OPEN-04 (Medium — Deterministic Password-Bridge Design on Phone/Email OTP Auth):** `derivePhoneBridgeCredentials` requires `FIREBASE_SERVICE_ACCOUNT_JSON` / Firebase Admin SDK custom-token minting (`createCustomToken`) to replace derived deterministic passwords cleanly without breaking existing signed-in users. Documented in [RECOMMENDED_REMEDIATION_PLAN.md](file:///D:/SKAVIA/docs/audit/RECOMMENDED_REMEDIATION_PLAN.md).
