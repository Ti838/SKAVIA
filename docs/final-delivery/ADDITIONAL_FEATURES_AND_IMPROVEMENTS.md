# Additional Features & Improvements Beyond Original SRS

All additions below extend SRS Section 6.2 ("Future Enhancements") and production operational security while strictly preserving SRS product boundaries:

1. **Double-Entry General Ledger & Automated Financial Accounting (`20261213000001`):**
   - Full 12-account Chart of Accounts (`1010`–`5030`), immutable `journal_entries` & `journal_lines`, `post_balanced_journal_entry` validation RPC (`Debit === Credit`), Trial Balance, Profit & Loss, and Balance Sheet endpoints (`/api/admin/finance/accounting`).
2. **Generalized Multi-Type Financial Document Engine & Public Non-PII QR Verification:**
   - Supports 10 canonical document classes (`SKV-RCP`, `SKV-INV`, `SKV-MIL`, `SKV-QTN`, `SKV-AGR`, `SKV-CRN`, `SKV-PAY`, `SKV-EXP`, `SKV-ERN`, `SKV-BRS`) via collision-proof `next_skavia_document_number`.
   - Native vector QR code rendered directly inside pure-TypeScript A4 and 80mm Thermal PDFs pointing to `https://skavia-bd.vercel.app/verify/[token]`, displaying verification authenticity without exposing user PII.
   - Multi-provider PDF attachment delivery across SMTP, Brevo, and Resend (`sendFinancialDocumentEmail`).
3. **Branch-Scoped Operational Expense Lifecycle:**
   - `expenses` table + Admin API (`/api/admin/finance/expenses`) + Maker-Checker approval (`submitted_by !== approved_by`) + automatic balanced ledger posting (`5020/5010/5030` Debit / `1020` Credit) & `SKV-EXP` voucher creation on payment.
4. **Centralized Pricing, Commission & Tax Policy Engine:**
   - Integer minor-unit (poisha) calculation (`pricing-calculator.ts`) eliminating floating-point rounding drift in team splits and proportional refunds, plus `tax_configurations` table honoring unregistered VAT (`0%` until official BIN is activated).
5. **Reversible Operational Archiving & Anti-Lockout Governance (`20261212000009`):**
   - Non-destructive archival (`archived_at`, `archived_by`) for invitations, tickets, approvals, payouts, and refunds plus Primary Super Admin anti-lockout guards and WebAuthn Passkeys.
6. **Android OTA Distribution & Signing Certificate Pinning (`app_releases`, `app_release_events`):**
   - SHA-256 APK signature pin enforcement in `system_settings`, `/download` auto-discovery, and Flutter in-app `/app-update` prompt flow.
7. **Dual-Provider Email Failover & Immutable Delivery Telemetry (`email_delivery_logs`):**
   - Configurable SMTP -> Brevo -> Resend priority failover with HTML-escaped branded templates covering invitations, OTPs, booking lifecycle, KYC decisions, disputes, payouts, receipts, and credit notes.
