# SKAVIA — Final Owner Actions Required Before Commercial Launch

Only decisions, credentials, physical device tests, and external authorizations that genuinely require the owner are listed below.

## 1. Credentials & External Provider Cutover
- **SSLCommerz Live Payments:** Replace Sandbox (`SSLCOMMERZ_IS_SANDBOX=true`) with live `SSLCOMMERZ_STORE_ID` and `SSLCOMMERZ_STORE_PASSWD` in Supabase Edge Function secrets and Vercel Environment Variables, and set `SSLCOMMERZ_IS_SANDBOX=false`.
- **Bangladesh SMS Carrier:** Configure `SMS_PROVIDER` and carrier API credentials in Vercel Environment Variables for phone SMS OTP (Email OTP is already operational).
- **Apple Developer Signing (iOS / macOS):** Add `APPLE_BUILD_CERTIFICATE_BASE64`, `APPLE_BUILD_CERTIFICATE_PASSWORD`, and `APPLE_PROVISION_PROFILE_BASE64` to GitHub Repository Secrets for signed `.ipa` / notarized `.dmg`.

## 2. Platform & Store Decisions
- **Android Play Store Application ID:** `android/app/build.gradle.kts` currently preserves `applicationId = "com.example.skavia"` for existing OTA APK upgrade continuity. Confirm whether to keep `com.example.skavia` for sideload/OTA only or assign a permanent Play Store package ID (e.g., `bd.skavia.app`) before Play Console submission.
- **Vercel Region & Analytics (`prj_0L7zwDASVxNgo7QG68fnOmdcajKP`):** Authorize switching `functionDefaultRegions` from `iad1` (measured `/api/health` avg `1090 ms` warm) to `sin1` (Singapore) or `bom1` (Mumbai) near Supabase APAC (`85–101 ms` warm), and authorize enabling Vercel Web Analytics.

## 3. Data & Auth Hygiene
- **Production Database Operational Rows (`mfsrvtvgjrwrwapkmlxg`):** `classify-production-state.mjs` confirmed `47` users (`46` `@gmail.com`, `1` `@smuct.ac.bd`), `2` admin profiles, `12` service requests, and `11` payments. Confirm whether to retain these as test/demo records or authorize a fresh `supabase db dump` backup + clean-slate purge before public launch.
- **Firebase Auth Test Users:** Delete the 4 non-primary Firebase Auth test users in Firebase Console, retaining Primary Super Admin (`tmarlT1I0EZ0qtFq53vDGPHst1m1`).

## 4. Physical Hardware Verification & Release Authorization
- **Physical Device QA:** Execute [PHYSICAL_DEVICE_TEST_CHECKLIST.md](file:///d:/SKAVIA/docs/audit/PHYSICAL_DEVICE_TEST_CHECKLIST.md) on real Android phone/tablet and iPhone/iPad hardware.
- **Git & Production Deploy:** Authorize committing/pushing local verified changes on `main` and deploying `admin-web` to Vercel production (`skavia-bd.vercel.app`).

## Exact Ready-to-Run Commands (Upon Owner Authorization)
1. **Commit & Push Local Verified Changes (`main`):**
   ```powershell
   git add -A
   git commit -m "feat(platform): complete 8-branch web pages, pricing/policies, multi-device presence & session lifecycle"
   git push origin main
   ```
   *(Vercel Git integration or `vercel --prod` will then deploy `https://skavia-bd.vercel.app`.)*
2. **Backup & Push Presence Migration (`mfsrvtvgjrwrwapkmlxg`):**
   ```powershell
   supabase db dump --remote -f C:\Users\Hp\skavia-backups\pre-presence-$(Get-Date -Format yyyyMMdd-HHmm).sql
   supabase db push --remote
   ```
