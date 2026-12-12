# Feature: Payments, Escrow & Worker Wallet

## 1. Escrow Architecture

SKAVIA guarantees payment safety through an automated escrow vault:
- **Upfront Escrow Deposit:** Customer deposits order funds prior to technician dispatch via SSLCommerz (bKash, Nagad, Visa, Mastercard).
- **Funds Lock:** Funds remain locked in `escrow_accounts` with status `held`. Neither the platform nor the worker can withdraw during active execution.
- **Atomic Settlement:** The default split is 15% SKAVIA / 85% worker / 0% customer surcharge. A separately approved commission rule can set another rate for new bookings; the selected rate and actual amounts are stored with the booking. Online settlement creates the ledger, invoice, and escrow records from that server-side snapshot.
- **Cash on Completion:** Logs the approved booking rate in the immutable `worker_commission_ledger` (`CASH_COMMISSION_DUE`). The due amount is offset against future verified worker earnings; no wallet balance is directly deducted.

---

## 2. Invoicing & Ledger Transparency

Detailed digital invoices (`InvoiceScreen`) show the actual worker/platform percentages derived from the settled amounts:
- Base service fee
- Consumed materials / parts
- Applicable VAT / AIT taxes
- Downloadable PDF receipt with unique QR transaction code
