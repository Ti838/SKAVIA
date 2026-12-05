# SKAVIA Complete Database Schema Architecture

**Engine:** Supabase Managed PostgreSQL `17.11.0.003` (Project Ref: `mfsrvtvgjrwrwapkmlxg`)  
**Migration Chain:** `supabase/migrations/20261204000001_...sql` through `20261204000017_production_completeness_and_security_hardening.sql` (72 Tables, RLS enabled on 100% of tables, zero seeded fake users/transactions).

## Domain Table Breakdown (72 Tables)
- **Identity, Auth & Sessions:** `users`, `roles`, `permissions`, `role_permissions`, `user_roles`, `admin_profiles`, `admin_invitations`, `user_addresses`, `user_sessions`, `user_devices`, `fcm_tokens`, `offline_sync_queue`
- **Organization & Profiles:** `customer_profiles`, `business_profiles`, `organization_profiles`, `organization_members`, `branches` (`8` canonical branches)
- **Skills, Taxonomy & Worker Ops:** `categories` (`6`), `services` (`18`), `skills` (`24`), `worker_profiles`, `worker_skills`, `worker_portfolio_items`, `portfolio_items`, `certificates`, `availability_slots`, `verifications`, `reputations`
- **Requirements, AI & Matching:** `requirements`, `requirement_skills`, `requirement_analyses` (Migration 17), `match_results`, `post_likes`, `post_comments`, `post_bids`
- **Service Execution, Projects & Teams:** `service_requests`, `projects`, `project_milestones`, `teams`, `team_members`, `tasks`
- **Financial & Settlement Ledger:** `commission_rules` (`15%`), `payments`, `invoices`, `transactions`, `wallets`, `worker_earnings`, `worker_commission_ledger`, `payout_requests`, `refund_requests`, `refund_audit_logs`, `settlement_reconciliations`, `payment_gateway_events`, `idempotency_keys`
- **Governance, Reviews, Disputes & Comms:** `reviews`, `complaints`, `disputes`, `support_tickets`, `ticket_messages`, `conversations`, `messages`, `notifications`, `user_notifications`, `approval_requests`, `audit_logs`, `app_releases`, `app_update_policies`, `app_update_audit_logs`, `webhook_events`, `background_jobs`, `file_metadata` (Migration 17)

See ER Diagrams: [database-er-diagram.mmd](../diagrams/database-er-diagram.mmd), [database-identity-org-er.mmd](../diagrams/database-identity-org-er.mmd), [database-matching-project-er.mmd](../diagrams/database-matching-project-er.mmd), [database-financial-governance-er.mmd](../diagrams/database-financial-governance-er.mmd).
