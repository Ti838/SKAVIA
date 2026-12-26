# Database schema

PostgreSQL 17 on Supabase. The schema is defined only by the files in `supabase/migrations/`. The tables below were listed from a database built by running all 48 migrations.

- 114 tables, all with row-level security on
- 2 views: `marketplace_public_profiles`, `published_services`
- 90 functions, including triggers

## Conventions

- A person is identified by the Firebase user ID, stored as text in `users.user_id`. Other records use UUIDs.
- `skavia_uid()` returns the signed-in person inside policies and functions.
- Money is stored in taka in columns that end in `_bdt` or name the amount.
- `audit_logs`, the journal and the commission ledger accept new rows only.
- Financial records use `ON DELETE RESTRICT` so that history cannot disappear with an account.
- A table with no policy can be reached only by the server.

## Tables

### Identity and access

| Table | Columns | Policies | Added in |
| --- | --- | --- | --- |
| `admin_branch_assignments` | 7 | Server only | `20261204000004` |
| `admin_invitations` | 28 | Server only | `20261204000004` |
| `admin_login_events` | 10 | Server only | `20261204000004` |
| `admin_passkeys` | 13 | Server only | `20261204000004` |
| `admin_profiles` | 17 | Server only | `20261204000004` |
| `admin_workspace_assignments` | 7 | 1 | `20261205000022` |
| `admin_workspaces` | 6 | 1 | `20261205000022` |
| `audit_logs` | 9 | 3 | `20261204000004` |
| `backup_verification_logs` | 9 | Server only | `20261204000004` |
| `permissions` | 7 | Server only | `20261204000004` |
| `role_permissions` | 4 | Server only | `20261204000004` |
| `roles` | 4 | 1 | `20261204000002` |
| `saved_workers` | 3 | 1 | `20261227000001` |
| `security_incidents` | 12 | Server only | `20261204000004` |
| `system_bootstrap_state` | 9 | Server only | `20261213000001` |
| `system_settings` | 5 | Server only | `20261204000004` |
| `user_addresses` | 14 | 1 | `20261204000002` |
| `user_blocks` | 3 | 1 | `20261227000001` |
| `user_notifications` | 11 | 1 | `20261204000008` |
| `user_permission_overrides` | 8 | Server only | `20261204000004` |
| `user_presence` | 7 | 2 | `20261223000002` |
| `user_presence_sessions` | 5 | 2 | `20261223000002` |
| `user_roles` | 3 | 4 | `20261204000002` |
| `user_sessions` | 18 | 1 | `20261204000002` |
| `users` | 23 | 3 | `20261204000002` |
| `webauthn_challenges` | 8 | Server only | `20261204000004` |

### Workers, customers and organizations

| Table | Columns | Policies | Added in |
| --- | --- | --- | --- |
| `availability_slots` | 6 | 4 | `20261204000005` |
| `certificates` | 8 | 4 | `20261204000005` |
| `customer_profiles` | 8 | 3 | `20261204000005` |
| `file_metadata` | 11 | 1 | `20261204000017` |
| `organization_members` | 7 | 4 | `20261204000005` |
| `organization_profiles` | 17 | 4 | `20261204000005` |
| `portfolio_items` | 6 | 4 | `20261204000005` |
| `reputations` | 7 | 1 | `20261204000008` |
| `verifications` | 10 | 2 | `20261204000005` |
| `worker_profiles` | 19 | 3 | `20261204000005` |
| `worker_skills` | 4 | 4 | `20261204000005` |

### Catalog, requirements and matching

| Table | Columns | Policies | Added in |
| --- | --- | --- | --- |
| `branches` | 7 | 1 | `20261204000003` |
| `categories` | 8 | 1 | `20261204000003` |
| `match_results` | 11 | 1 | `20261204000006` |
| `post_bids` | 10 | 3 | `20261204000007` |
| `post_comments` | 5 | 2 | `20261204000006` |
| `post_likes` | 3 | 3 | `20261204000006` |
| `requirement_analyses` | 13 | 2 | `20261204000017` |
| `requirement_skills` | 3 | 4 | `20261204000006` |
| `requirements` | 16 | 3 | `20261204000006` |
| `services` | 8 | 1 | `20261204000003` |
| `skills` | 6 | 1 | `20261204000003` |

### Bookings, projects and teams

| Table | Columns | Policies | Added in |
| --- | --- | --- | --- |
| `booking_quotes` | 16 | 2 | `20261220000001` |
| `booking_reschedule_requests` | 9 | 1 | `20261227000001` |
| `project_milestones` | 18 | 2 | `20261204000007` |
| `projects` | 12 | 3 | `20261204000007` |
| `service_request_otps` | 7 | Server only | `20261204000007` |
| `service_requests` | 25 | 3 | `20261204000007` |
| `tasks` | 17 | 3 | `20261204000007` |
| `team_members` | 9 | 1 | `20261204000007` |
| `teams` | 5 | 1 | `20261204000007` |

### Chat, notifications and support

| Table | Columns | Policies | Added in |
| --- | --- | --- | --- |
| `ai_conversations` | 10 | 1 | `20261224000001` |
| `ai_messages` | 9 | 1 | `20261224000001` |
| `complaints` | 11 | 2 | `20261204000008` |
| `contact_inquiries` | 8 | 1 | `20261204000008` |
| `conversations` | 7 | 3 | `20261204000008` |
| `dispute_notes` | 6 | Server only | `20261204000008` |
| `disputes` | 7 | 1 | `20261204000008` |
| `email_delivery_logs` | 11 | Server only | `20261205000019` |
| `fcm_tokens` | 7 | 1 | `20261204000008` |
| `messages` | 9 | 4 | `20261204000008` |
| `notifications` | 8 | 1 | `20261204000008` |
| `offline_sync_queue` | 10 | 1 | `20261204000008` |
| `reviews` | 8 | 2 | `20261204000008` |
| `support_tickets` | 23 | 3 | `20261205000019` |
| `ticket_messages` | 8 | 2 | `20261205000019` |

### Money

| Table | Columns | Policies | Added in |
| --- | --- | --- | --- |
| `chart_of_accounts` | 8 | Server only | `20261213000001` |
| `commission_rules` | 9 | Server only | `20261204000009` |
| `credit_notes` | 10 | 1 | `20261205000019` |
| `document_sequences` | 5 | Server only | `20261213000001` |
| `expenses` | 27 | Server only | `20261213000001` |
| `financial_document_events` | 7 | Server only | `20261213000001` |
| `financial_document_line_items` | 10 | 1 | `20261213000001` |
| `financial_documents` | 28 | 1 | `20261213000001` |
| `invoices` | 9 | 1 | `20261204000009` |
| `journal_entries` | 15 | Server only | `20261213000001` |
| `journal_lines` | 11 | Server only | `20261213000001` |
| `maker_checker_approvals` | 17 | Server only | `20261204000009` |
| `payment_receipts` | 16 | 1 | `20261205000019` |
| `payment_worker_allocations` | 5 | Server only | `20261205000024` |
| `payments` | 22 | 4 | `20261204000009` |
| `payout_requests` | 17 | 1 | `20261204000009` |
| `reconciliation_items` | 13 | Server only | `20261213000001` |
| `reconciliation_runs` | 13 | Server only | `20261204000009` |
| `refund_financial_allocations` | 10 | Server only | `20261205000024` |
| `refund_requests` | 16 | 1 | `20261204000009` |
| `tax_configurations` | 12 | 1 | `20261213000001` |
| `transactions` | 11 | 1 | `20261204000009` |
| `worker_commission_ledger` | 11 | 4 | `20261204000009` |
| `worker_earnings` | 9 | 4 | `20261204000009` |
| `worker_refund_recovery_ledger` | 10 | 1 | `20261205000024` |

### Staff and HR

| Table | Columns | Policies | Added in |
| --- | --- | --- | --- |
| `departments` | 8 | Server only | `20261205000020` |
| `internal_announcements` | 8 | 1 | `20261205000020` |
| `job_applications` | 12 | Server only | `20261205000020` |
| `job_postings` | 12 | 1 | `20261205000020` |
| `staff_attendance` | 8 | 1 | `20261205000020` |
| `staff_invitations` | 24 | Server only | `20261205000020` |
| `staff_leave_requests` | 11 | 1 | `20261205000020` |
| `staff_permission_assignments` | 8 | 1 | `20261212000002` |
| `staff_profiles` | 16 | 1 | `20261205000020` |
| `staff_schedules` | 9 | 1 | `20261205000020` |
| `staff_tasks` | 12 | 1 | `20261205000020` |

### Releases, legal and jobs

| Table | Columns | Policies | Added in |
| --- | --- | --- | --- |
| `app_release_events` | 13 | Server only | `20261204000010` |
| `app_releases` | 35 | Server only | `20261204000010` |
| `background_jobs` | 12 | Server only | `20261204000010` |
| `legal_policy_documents` | 24 | 1 | `20261205000025` |
| `policy_consent_events` | 10 | 1 | `20261205000025` |
| `webhook_events` | 10 | Server only | `20261204000010` |

## See also

[Migrations](migrations.md), [relationships](entity-relationships.md), [row-level security](rls-and-privileges.md).
