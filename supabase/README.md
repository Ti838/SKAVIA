# SKAVIA Supabase Backend & Database Guide

Modular PostgreSQL database migrations, reference seed data, Storage policies, and Deno Edge Functions powering the **SKAVIA** platform (Flutter mobile app + Next.js 15 Admin Web).

---

## 1. PostgreSQL Version & Supabase Compatibility

- **Target Engine:** **PostgreSQL 17** (primary production default on managed Supabase; supported upstream through November 2029).
- **Minimum Compatibility Floor:** PostgreSQL 15+ (`WITH (security_invoker = true)` views and `sha256()` bytea digest support).
- **Excluded / Unsupported Versions:** PostgreSQL 14 and below reached end-of-life and were retired by Supabase in July 2026. PostgreSQL 18 and 19 are not targeted until officially supported on managed Supabase.
- **Required Extensions (Schema: `extensions`):**
  - `uuid-ossp` — legacy UUID helper compatibility.
  - `pgcrypto` — cryptographic utilities and random byte generation.
  - `pg_trgm` — trigram similarity support for specialist/catalog text search.
- **No Deprecated Extensions:** Does not depend on `timescaledb` or `plv8`.

---

## 2. Directory Structure

```text
supabase/
├── config.toml                                      # Supabase CLI configuration (PG 17, migrations, seed)
├── README.md                                        # Backend entry guide (this file)
├── seed.sql                                         # Strictly static reference config (zero fake/demo users)
├── migrations/                                      # Ordered chronological migrations (source of truth)
│   ├── 20261204000001_extensions_and_helpers.sql
│   ├── 20261204000002_identity_roles_and_sessions.sql
│   ├── 20261204000003_branches_and_service_catalog.sql
│   ├── 20261204000004_admin_governance.sql
│   ├── 20261204000005_organizations_and_profiles.sql
│   ├── 20261204000006_requirements_feed_and_matching.sql
│   ├── 20261204000007_bookings_projects_teams_and_milestones.sql
│   ├── 20261204000008_messaging_notifications_reviews_and_disputes.sql
│   ├── 20261204000009_finance_escrow_ledger_and_payouts.sql
│   ├── 20261204000010_releases_webhooks_and_jobs.sql
│   ├── 20261204000011_functions_and_triggers.sql
│   ├── 20261204000012_indexes_and_rls_policies.sql
│   └── 20261204000013_storage_buckets_and_policies.sql
├── functions/                                       # Supabase Edge Functions (Deno)
│   ├── analyze-requirement/index.ts                 # Assistive requirement classification (AI + deterministic fallback)
│   ├── create-sslcommerz-session/index.ts           # Server-side payment session creation (15% / 85% / 0%)
│   └── verify-sslcommerz-ipn/index.ts               # Server-to-bank SSLCommerz IPN verification & settlement
├── scripts/
│   └── reset_test_data.sql                          # Test-only data reset (blocked unless session guard is set)
└── schema/                                          # Legacy Phase 1-8 incremental reference scripts (superseded by migrations/)
```

Detailed companion guides live under `docs/backend/`:
- [DATABASE.md](../docs/backend/DATABASE.md) — Schema domains, tables, relationships & constraints
- [MIGRATIONS.md](../docs/backend/MIGRATIONS.md) — Exact migration order & file-by-file breakdown
- [STORAGE.md](../docs/backend/STORAGE.md) — Storage buckets, folder hierarchy & RLS rules
- [API.md](../docs/backend/API.md) — Next.js API routes, Edge Functions & RPC contracts
- [SECURITY.md](../docs/backend/SECURITY.md) — Firebase UID bridge, RBAC/ABAC, RLS & triggers
- [WORKFLOWS.md](../docs/backend/WORKFLOWS.md) — Core business flows end-to-end

---

## 3. Seed Data Policy

`supabase/seed.sql` inserts **only approved platform configuration**:
- 7 canonical roles (`Super Admin`, `Company Admin`, `Branch Manager`, `Worker`, `Individual Customer`, `Business Client`, `Organization`)
- 8 specialization branches (`TECH`, `HOME`, `BIZ`, `AGRI`, `LOGI`, `DIGI`, `CONS`, `EVNT`)
- Canonical initial categories, active `0.1500` (15%) default commission rule, and 45 Enterprise Admin permissions + role mappings.

Zero fake users, demo accounts, projects, bookings, or payments are permitted in `seed.sql`. Super Admin identity preservation is handled separately during approved reset/setup procedures.

---

## 4. Local Setup & Verification

1. **Authenticate Supabase CLI (for linked or remote checks):**
   ```powershell
   npx supabase login
   ```
2. **Validate clean migration replay on local Docker Postgres (when Docker is available):**
   ```powershell
   npx supabase db reset --local
   ```
3. **Run repository automated test suites:**
   ```powershell
   # Flutter analyzer & tests
   flutter analyze --no-pub lib test
   flutter test --no-pub

   # Admin Web typecheck, lint, tests (including SQL/migration contract tests) & build
   cd admin-web
   npm run typecheck
   npm run lint
   npm run test
   npm run build
   ```

---

## 5. Backup, Recovery & Upgrade Procedure

- **Before Any Destructive Reset or Major PostgreSQL Upgrade:**
  1. Take a full PostgreSQL backup/snapshot via Supabase Dashboard or `pg_dump`.
  2. Export Super Admin governance rows (`users`, `user_roles`, `admin_profiles`, `admin_passkeys`, `admin_branch_assignments`) and verify backup readability before proceeding.
  3. Record backup verification results in `public.backup_verification_logs`.
- **PostgreSQL Minor & Major Upgrades:**
  - Always test new minor/major upgrades against a staging snapshot first, verify extensions and `pg_catalog` compatibility, obtain explicit production approval, and back up immediately before upgrading.
