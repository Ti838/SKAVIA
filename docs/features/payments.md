# Feature: Payments, Escrow & Worker Wallet

## 1. Escrow Architecture

SKAVIA guarantees payment safety through an automated escrow vault:
- **Upfront Escrow Deposit:** Customer deposits order funds prior to technician dispatch via SSLCommerz (bKash, Nagad, Visa, Mastercard).
- **Funds Lock:** Funds remain locked in `escrow_accounts` with status `held`. Neither the platform nor the worker can withdraw during active execution.
- **Atomic Settlement:** Upon customer OTP/sign-off confirmation, the authoritative settlement RPCs (`complete_payment_transaction` & `verify_job_otp_and_release_escrow`) execute:
  - **85%** credited to `worker_earnings` (`status = 'Pending'` during escrow, promoted to `'Available'` on verified completion).
  - **15%** retained as SKAVIA platform commission (`skavia_fee`).
  - **Cash on Completion:** Logs an immutable `15%` commission entry in `worker_commission_ledger` (`CASH_COMMISSION_DUE`), automatically offset against future online worker earnings.

---

## 2. Invoicing & Ledger Transparency

Detailed digital invoices (`InvoiceScreen`) provide line-item transparency:
- Base service fee
- Consumed materials / parts
- Applicable VAT / AIT taxes
- Downloadable PDF receipt with unique QR transaction code
