# SKAVIA Database Migrations Guide (`MIGRATIONS.md`)

All schema changes live as sequential, single-responsibility SQL files in `supabase/migrations/` paired with non-user configuration seeds in `supabase/seed.sql`.

---

## 1. Chronological Execution Sequence

| # | Filename | Responsibility & Key Dependencies |
|---|---|---|
| **01** | `20261204000001_extensions_and_helpers.sql` | Installs `uuid-ossp`, `pgcrypto`, `pg_trgm` in `extensions`; defines `STABLE public.skavia_uid()` |
| **02** | `20261204000002_identity_roles_and_sessions.sql` | Creates `users`, `roles`, `user_roles`, `user_addresses`, `user_sessions` |
| **03** | `20261204000003_branches_and_service_catalog.sql` | Creates `branches`, `categories`, `services`, `skills` before admin branch assignments |
| **04** | `20261204000004_admin_governance.sql` | Creates RBAC permissions, `admin_profiles`, `admin_branch_assignments`, invitations, passkeys, WebAuthn challenges, login events, immutable `audit_logs`, `security_incidents`, `system_settings`, backup logs |
| **05** | `20261204000005_organizations_and_profiles.sql` | Creates `organization_profiles`, `organization_members`, `customer_profiles`, `worker_profiles`, skills, portfolios, certificates, availability slots, `verifications` (FK -> `worker_profiles`), and `marketplace_public_profiles` view |
| **06** | `20261204000006_requirements_feed_and_matching.sql` | Creates `requirements`, `requirement_skills`, `match_results`, `post_comments`, `post_likes` |
| **07** | `20261204000007_bookings_projects_teams_and_milestones.sql` | Creates `service_requests`, `post_bids`, `service_request_otps`, `projects`, `teams`, `team_members`, `tasks` (with `updated_at`), `project_milestones` |
| **08** | `20261204000008_messaging_notifications_reviews_and_disputes.sql` | Creates `conversations`, `messages`, `notifications`, `user_notifications`, `fcm_tokens`, `offline_sync_queue`, `reviews`, `reputations`, `complaints`, `disputes`, `dispute_notes`, `contact_inquiries` |
| **09** | `20261204000009_finance_escrow_ledger_and_payouts.sql` | Creates `payments`, `invoices`, `transactions`, `maker_checker_approvals`, `payout_requests`, `worker_earnings`, `worker_commission_ledger`, `refund_requests`, `commission_rules`, `reconciliation_runs` |
| **10** | `20261204000010_releases_webhooks_and_jobs.sql` | Creates `app_releases`, `app_release_events`, `webhook_events`, `background_jobs` |
| **11** | `20261204000011_functions_and_triggers.sql` | Creates all `SECURITY DEFINER` RPCs (`SET search_path = pg_catalog, public`) and lifecycle/immutability triggers |
| **12** | `20261204000012_indexes_and_rls_policies.sql` | Creates all B-Tree/partial/unique indexes, enables RLS across all 68 tables, and attaches tenant/role RLS policies |
| **13** | `20261204000013_storage_buckets_and_policies.sql` | Configures structured domain buckets (`user-profiles`, `organization-assets`, `project-files`, `message-attachments`, `system-assets`, `app-releases`) and `storage.objects` RLS |
| **Seed** | `supabase/seed.sql` | Seeds roles, 8 branches, initial categories, 15% default commission rule, 45 admin permissions, and role-permission mappings |

---

## 2. Migration Rules for Developers

1. **Never edit an already-applied migration** after deployment; add a new timestamped migration (`YYYYMMDDHHMMSS_description.sql`).
2. **Separate schema (`migrations/`) from static config (`seed.sql`)**: never mix demo accounts or user data into migrations or `seed.sql`.
3. **Preserve strict dependency ordering**:
   - Tables referenced by foreign keys must precede dependent tables.
   - Tables & columns (`completed_at`, `joined_at`, `gateway_name`, `updated_at`) must exist before functions referencing them are created.
   - `ENABLE ROW LEVEL SECURITY` and policies are applied cleanly after tables and `public.skavia_uid()` exist.
4. **Relationship to Legacy `supabase/schema/`:** Files `01` through `13` under `supabase/schema/` served Phases 1–9. `supabase/migrations/` consolidates all schema fixes, organization tables, view parity, trigger protections, and clean indexes into a single baseline free of duplicate definitions or forward references.
