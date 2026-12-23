# SKAVIA — Integration & Dependency Audit (Phase 0)
- **Supabase:** Linked/configured via `SUPABASE_URL`, `SUPABASE_ANON_KEY`, `SUPABASE_SERVICE_ROLE_KEY`; 5 Edge Functions present.
- **Firebase:** Project `skavia-113a3` configured in `firebase_options.dart` and `admin-web`.
- **Email:** Multi-provider adapter (`smtp`, `brevo`, `resend`) in `admin-web/src/server/config/env.ts`; tested in `email-service.test.ts`.
- **Payments:** SSLCommerz Edge Functions (`create-sslcommerz-session`, `verify-sslcommerz-ipn`) + callback route; currently Sandbox (`SSLCOMMERZ_IS_SANDBOX=true`) awaiting live merchant credentials.
- **SMS OTP:** Adapter implemented; `SMS_PROVIDER` carrier credentials unset (Email OTP operational).
