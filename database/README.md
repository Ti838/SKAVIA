# SKAVIA Centralized Database Architecture (`database/`)

## Source of Truth Rule
- **Executable DDL & Migration Chain (Single Authoritative Source):** `../supabase/migrations/` (`20261204000001` through `20261213000001`). Never create a competing copy of executable DDL migrations here.
- **Modular Documentation, Security Matrix, Seed Taxonomy & Verification Tooling:** Maintained cleanly under `database/` so engineers, auditors, and CI verify schemas without drift.

## Directory Map
- `docs/` — Module-by-module entity specifications (Identity/Governance, Marketplace/Catalog, Operations/Projects, Financial Ecosystem/Ledger/Documents, Communications/Support/HR).
- `diagrams/` — Mermaid ERDs and financial/escrow state diagrams.
- `security/` — Row-Level Security (RLS), SECURITY DEFINER RPC privilege boundaries, and column-level grant matrix.
- `seeds/reference-data/` — Idempotent platform configuration seeds (`roles`, `branches`, `categories`, `commission_rules`, `chart_of_accounts`, `document_sequences`, `tax_configurations`).
- `seeds/production-bootstrap/` — Owner-controlled Primary Super Admin bootstrap contract (`system_bootstrap_state` + one-time token verification; zero hardcoded passwords or demo emails).
- `seeds/non-production/` — Explicitly quarantined non-production test harness guidance (blocked from execution against production).
- `scripts/` — Read-only backup snapshot exporter, clean-state auditor, and schema/migration parity verification scripts.
- `types/` — Shared canonical database contracts (Chart of Accounts codes, Financial Document types/prefixes, Expense categories).

## Verification Commands
```powershell
node database/scripts/verify-clean-state.mjs
node database/scripts/export-backup.mjs
```
