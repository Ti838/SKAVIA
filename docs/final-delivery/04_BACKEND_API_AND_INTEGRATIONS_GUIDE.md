# 04 — Backend API & Integrations Guide

- **Admin Financial APIs:**
  - `GET /api/admin/finance` & `POST /api/admin/finance/approvals` (Maker-Checker queue)
  - `POST /api/admin/finance/payouts/[id]/settle` & `POST /api/admin/finance/refunds/[id]/reconcile`
  - `GET /api/admin/finance/accounting` (Trial Balance, P&L, Balance Sheet, Tax Configs, Journal Entries)
  - `GET/POST /api/admin/finance/expenses` & `POST /api/admin/finance/expenses/[id]/action`
  - `GET/POST /api/admin/finance/documents` & `GET/POST /api/admin/finance/documents/[id]` (PDF download + Email delivery)
- **Public / Mobile APIs:**
  - `GET /api/public/receipts`, `GET /api/public/receipts/[id]/pdf`
  - `GET /api/public/documents`, `GET /api/public/documents/[id]/pdf`
  - `GET /api/public/verify/[token]` & Page `/verify/[token]` (Non-PII document verification)
  - `GET/POST /api/admin/auth/bootstrap` (Single-use cryptographic Primary Super Admin bootstrap lock)
- **Integrations:** Firebase Auth, Supabase PostgreSQL/Edge Functions/Storage, Resend & Brevo (with SMTP failover), SSLCommerz v4 (`SSLCOMMERZ_IS_SANDBOX=true` on current deployment).
