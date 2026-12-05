# SKAVIA — Payment, Ledger & Payout Verification

## 1. Preserved Business & Commission Invariants
- **Client Surcharge:** `0%` (`agreedTotal = workerAmount + skaviaFee`, no client surcharge added on top).
- **Platform Fee:** `15%` (`commission_rules.platform_fee_percent = 0.1500`, `AppConstants.defaultPlatformFeePercent = 0.15`).
- **Specialist / Worker Pool:** `85%` (`worker_earnings`, `project_milestones.worker_pool_bdt`).

## 2. Accurate Payment & Settlement Architecture (No False Escrow / Instant Payout Claims)
- **Online Checkout (`create-sslcommerz-session` + `verify-sslcommerz-ipn` + `/api/public/payments/callback`):**
  - Initiates server-side SSLCommerz v4 checkout using PostgreSQL-authoritative amounts and caller ownership checks.
  - Verifies success strictly via SSLCommerz Validation API (`validationserverAPI.php`), matching `tran_id`, `value_b` (`client_id`), currency (`BDT`), and expected amount (`complete_payment_transaction` RPC).
  - Phase E hardened `verify-sslcommerz-ipn` against unauthenticated `FAILED`/`CANCELLED` status transitions by requiring `verify_sign` MD5 validation, internal `service_role` Bearer token, or SSLCommerz gateway status confirmation.
- **Truthful Terminology Compliance (Zero-Fake Policy):**
  - Online checkout proceeds to the merchant SSLCommerz account and records SKAVIA PostgreSQL ledger statuses (`EscrowHeld` DB enum value -> `Released` upon Job OTP completion) — **it does NOT use an independent licensed custodial bank escrow trust account**.
  - Phase E removed misleading `"100% Escrow Protected"`, `"atomic bank escrow"`, and `"guaranteed weekly bank or MFS settlements"` claims across Flutter UI (`checkout_escrow_screen.dart`, `payment_disclaimer_card.dart`, `skavia_ai_service.dart`, `skavia_ai_fallback_engine.dart`) and Admin Web public pages (`PublicFooter.tsx`, `public-site-data.ts`, `AboutScreen.tsx`, `HowItWorksScreen.tsx`, `FaqScreen.tsx`, `ExperienceScreen.tsx`, `SpecialistsScreen.tsx`, `CinematicStoryModal.tsx`, `PublicWorkflowSections.tsx`, `DownloadHubScreen.tsx`, `ServicesCatalogScreen.tsx`, `callback/route.ts`).
- **Worker Payouts (`payout-adapter.ts` & `/api/admin/finance/payouts/[id]/settle`):**
  - `PAYOUT_DISBURSEMENT_MODE` defaults to manual Admin Finance Maker-Checker settlement (`AUTO_PAYOUT_UNCONFIGURED` when automated gateway keys are absent). Live bKash/Nagad/bank payout API disbursement is **NOT CONFIGURED** and must be processed manually outside automated disbursements.
- **SSLCommerz Refunds (`sslcommerz-refund.ts`):**
  - Calls SSLCommerz merchant refund API when store credentials and `bank_tran_id` exist; returns explicit error when gateway credentials or transaction references are absent.

## 3. Verification Classification
- **PASSED (Offline / Unit & Integration Tests):** `security_settlement_test.dart`, `finance-execution.test.ts` (commission split math, idempotency, negative guards, Maker-Checker RBAC, amount/currency rejection).
- **BLOCKED (Live Gateway E2E):** Live SSLCommerz sandbox/production money movement, live webhook callback against deployed Edge Function, and live SSLCommerz refund API call require merchant runtime credentials and user approval to hit live endpoints.
