# 02 — Database Schema, Migrations & Security Architecture

- **Authoritative Migrations:** `supabase/migrations/20261204000001` through `20261213000001` (36 forward-only SQL migrations synchronized on project `mfsrvtvgjrwrwapkmlxg`).
- **Centralized Module Specs & Tooling:** `database/` (`README.md`, `security/RLS_AND_PRIVILEGES_MATRIX.md`, `seeds/*`, `scripts/verify-clean-state.mjs`, `scripts/export-backup.mjs`, `types/skavia_database_contracts.ts`).
- **Security Controls:**
  - `skavia_uid()` resolves Firebase JWT `sub` cleanly across RLS policies.
  - Trigger locks prevent client privilege escalation (`users.active_mode`, `verification_status`, `user_sessions.app_scope`, `organization_profiles.verification_status`).
  - Financial settlement (`complete_payment_transaction`), proportional refund settlement (`settle_approved_refund`), double-entry journal posting (`post_balanced_journal_entry`), atomic document numbering (`next_skavia_document_number`), and owner bootstrap (`bootstrap_primary_super_admin_atomic`) are locked exclusively to `service_role`.
  - Ledger tables (`journal_entries`, `journal_lines`, `worker_commission_ledger`, `audit_logs`) enforce immutability via triggers.
