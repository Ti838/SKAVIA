# SKAVIA — Production Release, Backup & Rollback Runbook

**Release Candidate:** Flutter `1.0.1+2` / Admin Web `1.0.1` (`main` @ `ee2d16a` + local verified enhancements)

## 1. Environment Variables & Secrets Verification
- **Client-safe (`.env.example`):** `SKAVIA_WEB_ORIGIN`, `SKAVIA_RELEASE_CHANNEL`, `SUPABASE_URL`, `SUPABASE_ANON_KEY`, `ENABLE_FIREBASE_SUPABASE_JWT`, `SSLCOMMERZ_IS_SANDBOX`.
- **Server-only (Vercel & Supabase Edge Function Secrets — NEVER in client bundles):** `SUPABASE_SERVICE_ROLE_KEY`, `ADMIN_SESSION_SECRET`, `PRIMARY_SUPER_ADMIN_UID`, `SSLCOMMERZ_STORE_ID`, `SSLCOMMERZ_STORE_PASSWD`, `SMTP_*` / `BREVO_API_KEY` / `RESEND_API_KEY`, `SMS_PROVIDER` + carrier API key.

## 2. Database Backup & Restoration Procedure
- **Existing Verified Backups:** `C:\Users\Hp\skavia-backups\pre-purge-20261213` and `C:\Users\Hp\skavia-backups\pre-v1-clean-20261213`.
- **Pre-Change Backup Command:**
  ```powershell
  supabase db dump --remote -f C:\Users\Hp\skavia-backups\pre-release-$(Get-Date -Format yyyyMMdd-HHmm).sql
  ```
- **Production Record Classification (`mfsrvtvgjrwrwapkmlxg`):**
  - Structural/Catalog: `8` branches, `6` categories, `18` services, `24` skills, `12` roles, `48` permissions, `1` commission rule (`15%`).
  - Operational/Test: `47` users (`46` `@gmail.com`, `1` `@smuct.ac.bd`), `12` service requests (`8` Completed, `1` AwaitingPayment, `2` Accepted, `1` Requested), `11` payments (`8` Completed, `2` Failed, `1` Pending), `17` journal entries, `105` audit logs.
  - **Rule:** Do NOT delete operational, payment, journal, or audit rows without explicit owner sign-off and a fresh `supabase db dump` backup.

## 3. Vercel Region & Analytics Cutover (Recommended)
- **Measured Latency Evidence (2026-12-23):**
  - Direct to Supabase APAC (`mfsrvtvgjrwrwapkmlxg`): `18–19 ms` warm (`536 ms` cold).
  - `https://skavia-bd.vercel.app/api/health` via Vercel `iad1` (US East): `1048–1891 ms` (avg `1479 ms`).
- **Action:** Set `functionDefaultRegions` to `["sin1"]` (Singapore) or `["bom1"]` (Mumbai) and enable Vercel Web Analytics in Vercel Project Settings (`prj_0L7zwDASVxNgo7QG68fnOmdcajKP`).

## 4. Rollback Procedure
- **Web (`admin-web`):** Use Vercel Instant Rollback to previous `READY` production deployment (`dpl_2QYngVJv6NcJogcQBER6aHjST5Ru` or prior candidate) or `vercel rollback`.
- **Database:** Restore from the timestamped `C:\Users\Hp\skavia-backups\` SQL dump via `psql` after taking a snapshot of the current state.
- **Mobile OTA:** Publish a higher `buildNumber` or suspend the faulty `releaseId` in Super Admin `/releases`.

## 5. Verified curl.exe Latency Breakdown (2026-12-23)
| Target | Cold Sample | Warm Samples (2–4) | Observation |
|---|---|---|---|
| https://skavia-bd.vercel.app/ | dns=0.061s tcp=0.071s tls=0.153s ttfb=0.625s total=0.716s | 	tfb=0.203–0.235s total=0.316–0.360s | Edge CDN is fast |
| https://mfsrvtvgjrwrwapkmlxg.supabase.co/rest/v1/ | dns=0.017s tcp=0.033s tls=0.219s ttfb=0.235s total=0.236s | 	tfb=0.085–0.101s total=0.085–0.101s | Supabase is in APAC (~85–101 ms warm) |
| https://skavia-bd.vercel.app/api/health | dns=0.024s tcp=0.064s tls=0.167s ttfb=0.782s total=0.783s | 	tfb=1.141–1.283s total=1.142–1.283s | iad1 (US East) adds ~1.05s cross-region roundtrip per DB-backed API call |

**Backup Integrity Check (Read-Only):** Verified C:\Users\Hp\skavia-backups\pre-purge-20261213 and pre-v1-clean-20261213 contain complete per-table JSON exports (manifest.json 6,808 B, oles.json, permissions.json, udit_logs.json, etc.).
