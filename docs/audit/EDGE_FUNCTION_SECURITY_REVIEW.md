# SKAVIA — Edge Function Security Review

**Functions Directory:** `D:\SKAVIA\supabase\functions` (`verify_jwt: false` in `supabase/config.toml`; each function verifies caller auth/signatures explicitly in code).

## 1. Per-Function Audit Summary

| Edge Function | Caller Auth / Signature Check | Phase E Hardening Applied | Runtime Secret Dependencies |
|---|---|---|---|
| `verify-sslcommerz-ipn` | SSLCommerz Validation API (`validationserverAPI.php`) + Phase E `verify_sign` MD5 verification, constant-time `service_role` Bearer check, & `merchantTransIDvalidationAPI.php` query for `FAILED`/`CANCELLED` | RFC-1321 MD5 `verifySslCommerzSignature`, `UNAUTHORIZED_FAILURE_IPN` (`401`), IP isolate rate limit, sanitized 500 JSON errors | `SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY`, `SSLCOMMERZ_STORE_ID`, `SSLCOMMERZ_STORE_PASSWD`, `SSLCOMMERZ_IS_SANDBOX` |
| `create-sslcommerz-session` | Firebase JWKS (`jose`) or Supabase Auth JWT verification (`verifyCaller`); server-side order amount & 85/15 commission calculation | Removed hardcoded `timonbiswas33@gmail.com` / `01700000000` fallback, enforced user email/phone precheck, updated non-escrow messaging, sanitized 500 JSON errors | `SUPABASE_URL`, `SUPABASE_ANON_KEY`, `SUPABASE_SERVICE_ROLE_KEY`, `SSLCOMMERZ_STORE_ID`, `SSLCOMMERZ_STORE_PASSWD`, `SKAVIA_WEB_ORIGIN` |
| `send-push-notification` | Constant-time `service_role` Bearer OR Firebase JWKS caller linked via `conversations` or self `userId` | Constant-time string compare (`timingSafeEqualString`), 30/min per-UID isolate rate limit, sanitized 500 error JSON; **Flutter client payload aligned** (`userId`, `category`, `actionRoute`) | `FIREBASE_SERVICE_ACCOUNT_JSON` (**UNCONFIGURED / BLOCKED** for live delivery), `SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY` |
| `analyze-requirement` | Firebase JWKS or Supabase Auth JWT (`verifyCaller`); falls back cleanly to deterministic SRS rules | 20/min per-UID isolate rate limit, sanitized 500 error JSON | Optional `GROQ_API_KEY`, `OPENROUTER_API_KEY`, `HUGGINGFACE_TOKEN` |

## 2. Deployment & Runtime Status
- All 4 hardened Edge Functions were **deployed live** to `mfsrvtvgjrwrwapkmlxg` (`analyze-requirement` v3, `create-sslcommerz-session` v3, `verify-sslcommerz-ipn` v5, `send-push-notification` v3 — all `ACTIVE`, verified via `npx supabase functions list`).
- **Pending Live Runtime Secrets:** Live FCM delivery via `send-push-notification` remains `BLOCKED` until `FIREBASE_SERVICE_ACCOUNT_JSON` is set in Supabase Secrets.
