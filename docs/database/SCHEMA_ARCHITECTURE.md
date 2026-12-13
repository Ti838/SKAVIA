# SKAVIA Database Schema Architecture

**Source reviewed:** checked-in Supabase migrations through pending `20261212000005_security_advisor_hardening.sql`
**Production migration status:** linked production history is applied through `20261212000004`; `20261212000005` remains pending. See [End-to-End Production Review](../reports/SKAVIA_DATABASE_ARCHITECTURE_DOCUMENTATION.md).
**Logical inventory:** 94 unique `CREATE TABLE public.*` declarations across the migration chain
**Physical layout:** tables live in PostgreSQL's `public` schema. The domain groupings below are a documentation/catalog convention; they are not separate PostgreSQL schemas.

This catalog is derived from migration source, not a live database introspection. Recheck `supabase_migrations.schema_migrations` and compare the live catalog before describing production as current. Do not move tables or rename columns as a documentation-only cleanup; app/API/RLS dependencies need a reviewed migration and a recovery plan.

## Domain table catalog

### Identity and administrator governance

`users`, `roles`, `user_roles`, `user_addresses`, `user_sessions`, `permissions`, `role_permissions`, `user_permission_overrides`, `admin_profiles`, `admin_branch_assignments`, `admin_invitations`, `admin_passkeys`, `webauthn_challenges`, `admin_login_events`, `audit_logs`, `security_incidents`, `system_settings`, `backup_verification_logs`.

### Catalog, organizations, customers, and specialists

`branches`, `categories`, `services`, `skills`, `organization_profiles`, `organization_members`, `customer_profiles`, `worker_profiles`, `worker_skills`, `portfolio_items`, `certificates`, `availability_slots`, `verifications`.

### Requirements and matching

`requirements`, `requirement_skills`, `match_results`, `post_comments`, `post_likes`, `requirement_analyses`.

### Service requests, projects, and teams

`service_requests`, `post_bids`, `service_request_otps`, `projects`, `teams`, `team_members`, `tasks`, `project_milestones`.

### Communications, reviews, support, and receipts

`conversations`, `messages`, `notifications`, `user_notifications`, `fcm_tokens`, `offline_sync_queue`, `reviews`, `reputations`, `complaints`, `disputes`, `dispute_notes`, `contact_inquiries`, `email_delivery_logs`, `payment_receipts`, `credit_notes`, `support_tickets`, `ticket_messages`.

### Payments, commissions, refunds, and settlement

`payments`, `invoices`, `transactions`, `maker_checker_approvals`, `payout_requests`, `worker_earnings`, `worker_commission_ledger`, `refund_requests`, `commission_rules`, `reconciliation_runs`, `payment_worker_allocations`, `refund_financial_allocations`, `worker_refund_recovery_ledger`.

The schema default is 15% platform / 85% specialist / 0% broker. The admin flow supports approved global or branch commission rules; the rate is recorded on financial bookings. Commission changes require maker-checker approval. Confirm the live role/permission configuration and test a new booking before claiming a configured rate is active. Existing booking snapshots must not be rewritten when a rule changes.

### Release and background operations

`app_releases`, `app_release_events`, `webhook_events`, `background_jobs`.

### Internal teams and workspace administration

`departments`, `staff_profiles`, `job_postings`, `job_applications`, `staff_invitations`, `staff_attendance`, `staff_leave_requests`, `staff_schedules`, `staff_tasks`, `internal_announcements`, `admin_workspaces`, `admin_workspace_assignments`.

### Legal policy and consent

`legal_policy_documents`, `policy_consent_events`.

### Storage and AI metadata

`file_metadata`.

> Note: the domain lists above are organized by product responsibility and migration meaning; some tables are introduced or extended in later migrations. The table count is 94, with 94 unique public-table creation declarations in the checked-in chain.

## Migration order

Apply migrations in filename order through the approved Supabase migration workflow. The checked-in chain contains 31 files: core tables (`20261204000001`–`20261204000010`), functions/triggers and security/storage hardening (`20261204000011`–`20261204000017`), later security, HR, workspace, refund-ledger, and consent changes (`20261205000018`–`20261205000025`), service publication (`20261211000001`), and five December 12 follow-ups (`20261212000001`–`20261212000005`). Production is applied through `20261212000004`; `20261212000005` is pending. Some migrations alter policies, functions, or constraints without creating a table.

Check the actual files under [`supabase/migrations`](../../supabase/migrations). Migration descriptions do not replace a schema diff, RLS/policy review, backup/restore path, or live smoke check.

## Relationship diagrams

- [Complete ER diagram](../diagrams/database-er-diagram.mmd)
- [Identity and organization ER diagram](../diagrams/database-identity-org-er.mmd)
- [Requirements, matching, and projects ER diagram](../diagrams/database-matching-project-er.mmd)
- [Finance and governance ER diagram](../diagrams/database-financial-governance-er.mmd)
- [Refund and dispute workflow](../diagrams/workflow-dispute-refund-reconciliation.mmd)

## Database change checklist

1. Add a forward-only migration with constraints, indexes, grants, RLS policies, and rollback notes reviewed together.
2. Trace all Flutter, web, Edge Function, trigger, report, and diagram references before renaming or moving a field/table.
3. Verify maker-checker and idempotency behavior for financial changes; never edit historical booking snapshots to apply new rules.
4. Use a documented backup/restore path before a production migration. A GitHub repository or Android APK does not back up Supabase records or Storage objects.
5. Apply through the authorized deployment path, then record the live migration version, schema/RPC check, and a workflow smoke result.
