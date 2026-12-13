# SKAVIA Database Security, RLS & RPC Privilege Matrix

## Access Principle
- **`anon`**: No direct table access except explicitly scoped public views (`marketplace_public_profiles`, published `legal_policy_documents`, published `app_releases` read) and public Edge Functions / Next.js public API routes.
- **`authenticated` (Flutter Firebase-bridged JWT -> `public.skavia_uid()`)**: Own-row SELECT/INSERT/UPDATE via strict RLS + trigger guards blocking privileged column mutation (`protect_users_privileged_fields`, `protect_worker_profiles_privileged_fields`, `fn_protect_user_session_privileged_fields`, `fn_protect_organization_privileged_fields`, `fn_protect_support_ticket_requester_update`).
- **`service_role` (Next.js Admin Backend + Edge Functions)**: Authoritative settlement (`complete_payment_transaction`), proportional refund settlement (`settle_approved_refund`), double-entry journal posting (`post_balanced_journal_entry`), atomic document numbering (`next_skavia_document_number`), initial Super Admin bootstrap (`bootstrap_primary_super_admin_atomic`), and RBAC/branch-scoped Admin Web operations.

## Financial Tables Protection Matrix
| Table | RLS Enabled | `anon` | `authenticated` | `service_role` |
|---|---|---|---|---|
| `payments` | Yes | None | Own rows (`client_id = skavia_uid()`) read-only | Full |
| `invoices` / `payment_receipts` / `credit_notes` | Yes | None | Own `client_id` / payment party read-only | Full |
| `financial_documents` & `_line_items` | Yes | None | `owner_user_id` or `counterparty_user_id` read-only | Full |
| `financial_document_events` | Yes | None | None | Full |
| `chart_of_accounts`, `journal_entries`, `journal_lines` | Yes | None | None (immutable triggers block UPDATE/DELETE) | Full (INSERT/SELECT only) |
| `expenses`, `reconciliation_runs`, `reconciliation_items` | Yes | None | None | Full |
| `tax_configurations` | Yes | None | SELECT only | Full |
| `system_bootstrap_state` | Yes | None | None | Full |
