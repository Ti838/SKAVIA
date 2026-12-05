# Production Deployment Pre-Flight Checklist

Before deploying updates to production, verify every checkpoint below:

### 1. Security & Secrets
- [ ] No server secret keys (e.g. `SUPABASE_SERVICE_ROLE_KEY`, `SSLCOMMERZ_STORE_PASSWD`) exist in mobile source code.
- [ ] Database SQL migrations `01` through `17` executed idempotently in strict numeric order with RLS active and `STABLE public.skavia_uid()` JWT Bridge enabled (Firebase Third-Party Auth).
- [ ] Server-side OTP (SMS gateway / SMTP / Resend), SSLCommerz store credentials, and `ADMIN_SESSION_SECRET` configured in server environment (never in mobile binaries).
- [ ] WebAuthn / Passkey relying party ID is configured for the production domain.
- [ ] SSLCommerz IPN endpoint is configured with hash/val_id validation & idempotent settlement.

### 2. Mobile App Quality
- [ ] `flutter analyze --no-pub lib test` exits with code 0 (zero errors, zero warnings).
- [ ] All 222 Flutter unit & widget tests pass cleanly (`flutter test --no-pub`).
- [ ] Release APK is signed with production release keystore.
- [ ] SHA-256 hash matches the database release manifest.
- [ ] Small screen (320dp) and 2.0x font scaling checked with zero RenderFlex overflow.

### 3. Web & Distribution Quality
- [ ] `npm run lint` passes with `--max-warnings=0`.
- [ ] `npm run typecheck` passes with zero errors.
- [ ] All 79 Vitest tests pass cleanly (`17` suites).
- [ ] Production build succeeds (`next build`).
- [ ] Google Fonts loads without run-time failure on Vercel.
