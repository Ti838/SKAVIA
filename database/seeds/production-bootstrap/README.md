# SKAVIA Production & Non-Production Seed Policies
- **Reference Data (`../supabase/seed.sql`)**: Safe idempotent roles, 8 branches, categories, services, skills, permissions, default 15% commission rule, Tax UNCONFIGURED row, Chart of Accounts (`1010`–`5030`), and Document Sequences. Zero user/transaction rows.
- **Production Bootstrap (`production-bootstrap/`)**: Owner-controlled one-time setup via `bootstrap_primary_super_admin_atomic` and `system_bootstrap_state`. Zero hardcoded emails or default passwords.
- **Non-Production (`non-production/`)**: Reserved solely for automated unit/integration test fixtures (`in-memory-store.ts`). Blocked from executing against production.
