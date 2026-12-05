# SKAVIA — Recommended Next-Step Remediation Plan

Execute in order only after explicit owner review & approval:

## Phase 1 — Credentials, GitHub Security & Secrets (Owner `@Ti838`)
1. Rotate any API tokens referenced in `.gitleaksignore` (`lib/app/config/app_config.dart:52`, `admin-web/.env.example:27`) across Hugging Face / LLM / gateway dashboards.
2. Enable **Branch Protection** on `main` in `Ti838/SKAVIA` requiring PR review (`1` reviewer between `@Ti838` and `@Rakib-96`), passing CI checks, and Secret Scanning + Push Protection.
3. Explicitly authorize root `LICENSE` text update (and collaborator IP terms) to align `D:\SKAVIA\LICENSE` with [PROPRIETARY_PUBLIC_REPOSITORY.md](file:///D:/SKAVIA/docs/legal/PROPRIETARY_PUBLIC_REPOSITORY.md).

## Phase 2 — Supabase & Backend Rollout (Upon Approval)
1. Configure Supabase Edge Function secrets:
   - `FIREBASE_SERVICE_ACCOUNT_JSON` (for `send-push-notification`)
   - `SSLCOMMERZ_STORE_ID`, `SSLCOMMERZ_STORE_PASSWD`, `SSLCOMMERZ_IS_SANDBOX`
   - Optional `GROQ_API_KEY` / `OPENROUTER_API_KEY` / `HUGGINGFACE_TOKEN`
2. Push `supabase/migrations/20261205000018_chat_scoping_and_review_integrity.sql` (`npx supabase db push`).
3. Redeploy all 4 Edge Functions (`npx supabase functions deploy analyze-requirement create-sslcommerz-session verify-sslcommerz-ipn send-push-notification`).

## Phase 3 — Vercel & Mobile Auth Upgrade
1. Configure Vercel env vars for `admin-web` (`SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY`, `ADMIN_SESSION_SECRET`, `SMS_PROVIDER` + provider API credentials, `SMTP_*` / `RESEND_API_KEY`, `SSLCOMMERZ_*`) and deploy updated `admin-web`.
2. **Priority Auth Architecture Upgrade:** Replace deterministic bridge passwords in `admin-web/src/app/api/public/auth/{phone,email}/verify-otp/route.ts` with single-use Firebase Custom Tokens (`firebase-admin` `auth().createCustomToken(uid)`) once `FIREBASE_SERVICE_ACCOUNT_JSON` is provisioned on `admin-web`.

## Phase 4 — Android Release Signing & E2E Smoke Validation
1. Provision production keystore (`android/key.properties` / GitHub Actions secrets), verify `flutter build apk --release --split-per-abi`, and upload signed APK metadata to Admin Web `/releases`.
2. Execute live end-to-end staging tests: SSLCommerz sandbox checkout -> IPN `verify_sign` validation -> Job OTP release -> live FCM device push -> NID upload (`user-profiles/<uid>/verification-documents/...`) -> Finance Maker-Checker settlement.
