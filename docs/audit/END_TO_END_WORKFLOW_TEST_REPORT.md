# SKAVIA — End-to-End Workflow Test Report

**Audit Date:** 2026-12-23  
**Test Suites Executed:**
- `admin-web` Vitest (`npm test`): **27 files / 130 tests passed**
- `flutter test --no-pub`: **251 tests passed** (`flutter analyze`: 0 issues)
- `supabase db lint --remote`: **0 schema errors** (`mfsrvtvgjrwrwapkmlxg`)
- `scripts/check-release-consistency.mjs`: **OK** (`App 1.0.1+2`, `Web 1.0.1`)

## Workflow Verification Matrix

| Workflow | Verification Method | Evidence | Status |
|---|---|---|---|
| **Booking -> Chat -> Quote Negotiation -> Payment Gate** | Dart unit/widget tests + SQL migration `20261220000001` + `supabase db lint --remote` | `flutter test` (booking/chat/settlement suites) + `booking_quotes` RLS & `uq_booking_quotes_one_pending` | PASS (Automated) / NOT TESTED (Physical Device) |
| **85% / 15% / 0% Commission & Escrow Settlement** | Vitest (`pricing-calculator.test.ts`, `finance-execution.test.ts`, `financial-ecosystem-security.test.ts`) + Dart (`security_settlement_test.dart`) | Server-side calculation & Maker-Checker (`Maker != Checker`) verified | PASS (Automated) |
| **SSLCommerz Live Payment Gateway** | Edge Functions (`create-sslcommerz-session`, `verify-sslcommerz-ipn`) + callback route | Sandbox mode (`SSLCOMMERZ_IS_SANDBOX=true`) only | BLOCKED (Awaiting Live Merchant Credentials) |
| **4-Surface Admin Portal Isolation & RBAC/ABAC** | Vitest (`admin-api-security.test.ts`, `surface-invitation-passkey.test.ts`, `rbac-abac.test.ts`) + Playwright `portal.spec.ts` | Unauthenticated `/dashboard`, `/super-admin`, `/company-admin`, `/branch-manager`, `/hr` redirect fail-closed; API routes reject unauthorized calls | PASS |
| **Admin Invitation -> Verify -> Activate -> Approve** | Vitest (`surface-invitation-passkey.test.ts`) + Playwright `/activate` invalid token test | Single-use expiring token lifecycle verified in integration tests | PASS |
| **Email & SMS OTP** | Vitest (`email-service.test.ts`, `sms-otp.test.ts`) | Email multi-provider adapter tested; SMS adapter tested in unit harness, carrier creds unset | PASS (Email) / BLOCKED (Live SMS Carrier) |
| **Flutter Session Persistence & Offline Handling** | `lib/app/bootstrap.dart` code inspection + `flutter test` | Waits for `authStateChanges().first` (8s timeout) & `restoreDesktopSessionIfAvailable()` before Supabase init | PASS (Automated) / NOT TESTED (Physical Device Cold Reboot) |
| **Public Website Discovery, 8 Branches & Pricing** | Vitest (`public-branches-and-pages.test.ts`) + `next build` (105 routes) + Playwright `public-routes-responsive.spec.ts` | All 8 branch routes, `CORP->BIZ` redirect, `/pricing` calculator, `/refund-policy`, `/community-guidelines`, `?branch=AGRI` | PASS |
