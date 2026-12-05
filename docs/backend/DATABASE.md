# SKAVIA Database Architecture (`DATABASE.md`)

**Database Engine:** PostgreSQL 17 (Supabase compatible, PG 15+ minimum)  
**Primary Key Identity Convention:** Firebase Auth UID (`TEXT`) on `public.users(user_id)`; UUID primary keys (`gen_random_uuid()`) across domain entities.

---

## 1. Domain Overview (One Integrated Platform Database)

All Flutter mobile workflows, Next.js Admin Web portals, and Supabase Edge Functions share a single relational database organized into 12 functional domains:

1. **Identity, Roles & Sessions (`02_identity_roles_and_sessions.sql`)**
   - `users`: Master account table keyed by Firebase UID (`active_mode` in `customer | worker | business`).
   - `roles`, `user_roles`: Many-to-many role assignments across the 7 canonical roles.
   - `user_addresses`: Saved multi-location service addresses.
   - `user_sessions`: Active mobile/web sessions, Admin Step-Up windows, and pre-auth 6-digit OTP challenges (`app_scope IN ('phone_otp', 'email_otp')`).

2. **Branches & Service Catalog (`03_branches_and_service_catalog.sql`)**
   - `branches`: 8 specialization branches (`HOME`, `TECH`, `AGRI`, `LOGI`, `DIGI`, `BIZ`, `CONS`, `EVNT`).
   - `categories`, `services`, `skills`: Normalized taxonomy mapping categories -> services -> required/worker skills.

3. **Administration & Governance (`04_admin_governance.sql`)**
   - `permissions`, `role_permissions`, `user_permission_overrides`: 45-permission RBAC + ABAC overrides (`DENY` overrides `ALLOW`).
   - `admin_profiles`, `admin_branch_assignments`, `admin_invitations`: Admin governance (`is_primary_super_admin` single-root guard, branch-scoped Branch Managers).
   - `admin_passkeys`, `webauthn_challenges`, `admin_login_events`: FIDO2/WebAuthn credentials & security audit trail.
   - `audit_logs`, `security_incidents`, `system_settings`, `backup_verification_logs`: Append-only audit log (`trg_audit_logs_immutable`) & governance configuration.

4. **Organizations, Customers, Workers & KYC (`05_organizations_and_profiles.sql`)**
   - `organization_profiles`, `organization_members`: Unified institutional/business accounts (`Owner | Admin | Manager | Member`).
   - `customer_profiles`: Consumer & business billing profiles optionally linked to `organization_profiles`.
   - `worker_profiles`, `worker_skills`, `portfolio_items`, `certificates`, `availability_slots`, `verifications`: Specialist capabilities, availability windows, and KYC review records (with verified FK `verifications.worker_profile_id -> worker_profiles`).
   - `marketplace_public_profiles`: `security_invoker = true` SQL view joining active verified/available worker summaries with public display names and branch/category metadata.

5. **Marketplace Requirements, Feed & Matching (`06_requirements_feed_and_matching.sql`)**
   - `requirements`, `requirement_skills`: Customer job posts & weighted skill demands.
   - `match_results`: Persisted rule-based weighted match scores (`skill_score`, `distance_score`, `rating_score`, `rate_score`, `experience_score`).
   - `post_comments`, `post_likes`: Community feed interactions.

6. **Service Requests, Projects, Teams, Tasks & Milestones (`07_bookings_projects_teams_and_milestones.sql`)**
   - `service_requests`, `post_bids`, `service_request_otps`: Direct dispatch bookings, competitive worker bids, and 4-digit arrival handshake OTP vault (hashed + 5-attempt lockout).
   - `projects`, `teams`, `team_members`, `tasks`, `project_milestones`: Complex commercial engagements, Team Leader assignments, task deliverables/revisions, and generated-column milestone fee splits (`skavia_fee_bdt`, `worker_pool_bdt`).

7. **Messaging, Notifications, Reviews & Disputes (`08_messaging_notifications_reviews_and_disputes.sql`)**
   - `conversations`, `messages`: Real-time participant-scoped threads & attachments.
   - `notifications`, `user_notifications`, `fcm_tokens`: In-app alerts, deduplicated broadcast notifications, and push device tokens.
   - `offline_sync_queue`: Idempotent replay log for offline mobile mutations.
   - `reviews`, `reputations`: Star ratings and server-aggregated specialist reputation scores.
   - `complaints`, `disputes`, `dispute_notes`, `contact_inquiries`: Escalation workflows & public web inquiries.

8. **Finance, Escrow, Ledgers & Payouts (`09_finance_escrow_ledger_and_payouts.sql`)**
   - `payments`, `invoices`, `transactions`: Gateway-verified settlement ledger (`tran_id`, `val_id`, `idempotency_key`).
   - `worker_earnings`, `worker_commission_ledger`: Pending/Available/Withdrawn earnings (split by `team_members` allocations on projects) + immutable append-only Cash-on-Completion 15% commission debt ledger (`trg_worker_commission_ledger_immutable`).
   - `maker_checker_approvals`, `payout_requests`, `refund_requests`, `commission_rules`, `reconciliation_runs`: Dual-approval financial governance (`checker_user_id <> maker_user_id`).

9. **OTA Releases, Webhooks & Background Jobs (`10_releases_webhooks_and_jobs.sql`)**
   - `app_releases`, `app_release_events`: Signed Android/iOS distribution manifests & SHA-256 verification telemetry.
   - `webhook_events`: Deduplicated gateway webhook log (`UNIQUE (provider, event_key)`).
   - `background_jobs`: Retryable asynchronous maintenance & notification job queue (`Queued | Processing | Completed | Failed | DeadLetter`).

---

## 2. Core Referential Integrity & Immutability Rules

- **User Deletion Semantics:** Operational history uses `ON DELETE RESTRICT` where financial/audit accountability must never vanish (`maker_checker_approvals.maker_user_id`, `payout_requests.worker_profile_id`, `worker_commission_ledger.worker_profile_id`, `refund_requests.payment_id`).
- **Append-Only Tables:** `audit_logs` and `worker_commission_ledger` reject all `UPDATE` and `DELETE` statements at the trigger layer (`BEFORE UPDATE OR DELETE`).
- **Client Field Protection:** `BEFORE UPDATE` triggers on `users`, `worker_profiles`, and `service_requests` reject direct `anon` / `authenticated` REST mutations to status, KYC state, reputation counters, agreed prices, payment/escrow flags, or OTP hashes — forcing transitions through server-verified `SECURITY DEFINER` RPCs or `service_role` routes.
