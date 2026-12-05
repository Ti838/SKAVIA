# SKAVIA Production Deployment Guide

## 1. Database & Edge Functions (Supabase)
- Linked project: `mfsrvtvgjrwrwapkmlxg` (`PostgreSQL 17.11`).
- Migration chain: `supabase/migrations/01..17` + reference seed `supabase/seed.sql`.
- Edge Functions:
  ```powershell
  npx supabase functions deploy --no-verify-jwt --use-api
  ```
- Required Supabase Secrets:
  - `FIREBASE_PROJECT_ID=skavia-113a3`
  - `FIREBASE_SERVICE_ACCOUNT_JSON` (required for `send-push-notification` live FCM v1 dispatch)
  - `SSLCOMMERZ_STORE_ID`, `SSLCOMMERZ_STORE_PASSWD`, `SSLCOMMERZ_IS_SANDBOX`
  - `OPENROUTER_API_KEY` / `GROQ_API_KEY` (optional; falls back cleanly to SRS rule engine)
  - `SKAVIA_WEB_ORIGIN=https://skavia-bd.vercel.app`

## 2. Web Portal & Admin Console (`admin-web` on Vercel)
- Deployed target: `https://skavia-bd.vercel.app`.
- Configure `ADMIN_SESSION_SECRET`, `NEXT_PUBLIC_SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY`, `PRIMARY_SUPER_ADMIN_UID`, and optional multi-host subdomain vars (`NEXT_PUBLIC_PUBLIC_HOST`, `NEXT_PUBLIC_ADMIN_HOST`, `NEXT_PUBLIC_SUPERADMIN_HOST`) + `SMTP_*` / `RESEND_API_KEY`.
- Re-deploy Vercel cleanly only after owner approval and post-test `npm run build` verification.

## 3. Android Release APK (`deploy-release.ps1`)
- Build split APKs (`flutter build apk --release --split-per-abi`), compute SHA-256 & signing cert fingerprint, and publish via `/api/admin/releases` into private `app-releases` storage bucket.
