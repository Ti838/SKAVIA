# SKAVIA — Final Release Blockers & External Gates

**Audit Date:** 2026-12-23  
**Honest Release Classification:** Code & automated test suites pass locally, **but commercial production launch is BLOCKED on external owner actions/credentials and data hygiene** listed below.

## 1. P0 Blockers (Must Resolve Before Commercial Public Traffic)
1. **Production Database Contains Seeded/Test Operational Data:** `node database/scripts/verify-clean-state.mjs` against `mfsrvtvgjrwrwapkmlxg` reported `users: 47`, `customer_profiles: 28`, `worker_profiles: 16`, `service_requests: 12`, `projects: 8`, `payments: 11`, `journal_entries: 17`, `audit_logs: 105`. Owner must confirm whether to purge/reset test operational rows or retain as staging/demo data before public launch.
2. **SSLCommerz Sandbox Mode Only:** `SSLCOMMERZ_IS_SANDBOX=true`. Live BDT checkout requires owner's live `SSLCOMMERZ_STORE_ID` and `SSLCOMMERZ_STORE_PASSWD` in Supabase Edge Function secrets & Vercel env.
3. **Firebase Auth Test Users:** 4 non-primary Firebase Auth test accounts noted in `SKAVIA_FINAL_RELEASE_READINESS_REPORT.md` require manual deletion in Firebase Console (retaining Primary Super Admin `tmarlT1I0EZ0qtFq53vDGPHst1m1`).
4. **Uncommitted Local Changes:** All Phase 0–5 additions/fixes (`docs/audit/*`, 8-branch landing pages, `/pricing`, `/refund-policy`, `/community-guidelines`, `DataTable` accessibility, `ServicesCatalogScreen` query hydration) are local until authorized for `git commit`/`push` and Vercel production deployment.

## 2. P1 / P2 External Dependencies & Platform Gates
5. **Bangladesh Carrier SMS OTP:** `SMS_PROVIDER` credentials unset (Email OTP works live).
6. **Android Play Store Application ID:** `android/app/build.gradle.kts` uses `applicationId = "com.example.skavia"` (intentionally preserved for OTA APK upgrade continuity, but Google Play rejects `com.example.*` for new Play Console listings). Owner must decide final Play Store package ID vs. sideload APK continuity.
7. **iOS & macOS Signed Distribution:** Apple Developer Program certificates, provisioning profiles, and macOS runner secrets required for signed `.ipa` and notarized `.dmg`.
8. **Vercel Region & Analytics:** Recommend switching `functionDefaultRegions` from `iad1` to `sin1`/`bom1` and enabling Vercel Web Analytics.
9. **Physical Device Testing:** Physical Android/iOS device E2E (camera, GPS, push notifications, biometric FaceID/fingerprint, SSLCommerz live MFS redirect) was **NOT TESTED** in this environment (verified via Dart unit/widget tests and static analysis only).

## Measured Latency & Backup Verification Update (2026-12-23)
- **Verified Local Backups:** C:\Users\Hp\skavia-backups\pre-purge-20261213 and pre-v1-clean-20261213.
- **Measured iad1 Penalty:** /api/health averages 1479 ms from Bangladesh vs. 19 ms warm direct to Supabase APAC; switching Vercel unctionDefaultRegions to sin1 or om1 is strongly recommended before launch.

## Closure Update (2026-12-23)
- All code-level defects, audit script failures, and Firebase CLI cache issues are resolved. Remaining items are strictly owner-gated credentials, store/region decisions, physical device QA, and Git/Vercel deployment authorization summarized in docs/audit/FINAL_OWNER_ACTIONS.md.
