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

## 2. Contents

- `migrations/`: the schema, 48 files in order. The only source of truth.
- `functions/`: `analyze-requirement`, `create-sslcommerz-session`, `send-push-notification`, `sync-firebase-auth`, `verify-sslcommerz-ipn`.
- `seed.sql`: roles, permissions, branches, categories and the 15% rule.
- `scripts/reset_test_data.sql`: clears a test database.
- `config.toml`: CLI configuration.

Guides: [backend](../docs/backend/overview.md), [schema](../docs/database/schema.md), [migrations](../docs/database/migrations.md), [storage](../docs/backend/storage.md), [security](../docs/security/security.md), [deployment](../docs/deployment/supabase.md).

---

## 3. Seed Data Policy

`supabase/seed.sql` inserts **only approved platform configuration**:
- 7 canonical roles (`Super Admin`, `Company Admin`, `Branch Manager`, `Worker`, `Individual Customer`, `Business Client`, `Organization`)
- 8 specialization branches (`TECH`, `HOME`, `BIZ`, `AGRI`, `LOGI`, `DIGI`, `CONS`, `EVNT`)
- Canonical initial categories, active `0.1500` (15%) default commission rule, and 48 permissions with their role mappings.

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
