# SKAVIA Financial Ecosystem Architecture & Accounting Specification

## 1. Core Financial Invariants
1. **Default Commission Model (Config-Driven):** Global default is **15% SKAVIA Platform Fee / 85% Specialist Pool / 0% Client Surcharge**, resolved atomically by `resolve_commission_rate(branch_id, category_id)` (priority: `branch+category > branch > category > global > 0.1500`). Historical bookings preserve `commission_percent_snapshot` and are never rewritten retroactively when rules change.
2. **Double-Entry General Ledger:** Every verified financial event posts a strictly balanced journal entry via `post_balanced_journal_entry(...)` into `journal_entries` + `journal_lines` (`SUM(debit_bdt) = SUM(credit_bdt)` and `SUM > 0`). Journal entries and lines are protected by `BEFORE UPDATE OR DELETE` immutability triggers.
3. **Minor-Unit Arithmetic:** Server TypeScript calculations (`pricing-calculator.ts`) execute in integer poisha (`Math.round(amount * 100)`) and allocate multi-worker split residuals deterministically to the primary/last worker share so `SUM(worker_allocations) === worker_pool`.
4. **VAT / Tax Honesty:** `tax_configurations` defaults to `BD-VAT-UNCONFIGURED` (`rate_percent = 0.0000`, `applies_to = 'none'`, `tax_registration_number = NULL`). Zero VAT is charged or claimed until an official verified BIN/tax registration is activated.
5. **Protected-Payment / Escrow Custody Disclosure:** Client online payments via SSLCommerz (bKash, Nagad, Cards, Bank) are verified server-side and held under escrow accounting custody (`2010 Customer Escrow Liability`) until customer Job OTP verification releases worker earnings (`2020 Worker Earnings Payable`) and commission revenue (`4010 Platform Commission Revenue`). Worker disbursements operate via **Maker-Checker approval + manual official MFS/Bank transfer settlement** (`AUTO_PAYOUT_UNCONFIGURED` — automated B2C MFS payout APIs remain unconfigured).

## 2. Chart of Accounts (`chart_of_accounts`)
| Code | Account Name | Type | Normal Balance |
|---|---|---|---|
| `1010` | Gateway Clearing Receivable (SSLCommerz / MFS) | Asset | Debit |
| `1020` | Platform Operating Cash & Bank | Asset | Debit |
| `1030` | Worker Cash Commission & Recovery Receivable | Asset | Debit |
| `2010` | Customer Escrow Liability | Liability | Credit |
| `2020` | Worker Earnings Payable | Liability | Credit |
| `2030` | Tax & VAT Payable | Liability | Credit |
| `2040` | Pending Refunds Payable | Liability | Credit |
| `4010` | Platform Commission Revenue | Revenue | Credit |
| `4020` | Adjustment & Miscellaneous Fee Revenue | Revenue | Credit |
| `5010` | Payment Gateway Charges Expense | Expense | Debit |
| `5020` | Operating & Administrative Expenses | Expense | Debit |
| `5030` | Refund Absorption & Write-off Expense | Expense | Debit |

## 3. Generalized Financial Document Types (`document_sequences` & `financial_documents`)
All official numbers are allocated atomically using row locks (`next_skavia_document_number(p_doc_type)`):
- `SKV-RCP-YYYY-NNNNNN` — Payment Receipt (`payment_receipt`)
- `SKV-INV-YYYY-NNNNNN` — Service Invoice (`service_invoice`)
- `SKV-MIL-YYYY-NNNNNN` — Project Milestone Invoice (`milestone_invoice`)
- `SKV-CRN-YYYY-NNNNNN` — Refund Credit Note (`refund_credit_note`)
- `SKV-PAY-YYYY-NNNNNN` — Payout Voucher (`payout_receipt`)
- `SKV-EXP-YYYY-NNNNNN` — Operational Expense Voucher (`expense_voucher`)
- `SKV-QTN-YYYY-NNNNNN` — Quotation / Estimate (`quotation`)
- `SKV-AGR-YYYY-NNNNNN` — Escrow Agreement Summary (`agreement_summary`)
- `SKV-ERN-YYYY-NNNNNN` — Worker Earnings Statement (`earnings_statement`)
- `SKV-BRS-YYYY-NNNNNN` — Branch Financial Statement (`branch_statement`)
- `SKV-JRN-YYYY-NNNNNN` — Double-Entry Journal Reference (`journal_entry`)

## 4. Public Verification Without PII (`/verify/[token]`)
Every generated A4 and 80mm Thermal PDF embeds a native vector QR code pointing to `https://skavia-bd.vercel.app/verify/[document_number]`. Public verification returns strictly `verified`, `documentNumber`, `documentType`, `status`, `issuedAt`, `currency`, `totalBdt`, and `branchName` — zero customer phone, email, address, NID, or bank/MFS account details are exposed.
