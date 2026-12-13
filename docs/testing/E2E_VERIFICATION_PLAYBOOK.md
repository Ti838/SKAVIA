# SKAVIA Phase 6 — Fresh Database, First-Time Onboarding & Multi-Account E2E Verification Playbook

## 1. Fresh Empty Platform Baseline
Before inviting human testers or running staging end-to-end verification, confirm the platform begins with **zero** user-generated business records:

- `users`: only bootstrap platform admin(s) (no pre-seeded fake customers, workers, or business clients)
- `worker_profiles`, `customer_profiles`, `service_requirements`, `service_requests`, `projects`, `teams`, `tasks`, `project_milestones`, `reviews`, `complaints`, `disputes`, `payments`, `payouts`, `refunds`, `notifications`: **0 records**
- Static system metadata **must** exist:
  - `branches`, `categories`, `services`, `skills` (`00`–`12` schema setup)
  - `roles` (`Primary Super Admin`, `Company Admin`, `Branch Manager`, `Finance Officer`, `Verification Officer`, `Support & Dispute Officer`, `Read-Only Auditor`), `permissions` (45 entries), `role_permissions` (`12_phase6_integration_and_onboarding_parity.sql`)
- Every screen renders explicit, non-error empty states when 0 records exist (never showing "table empty" errors or fabricated placeholder stats/APK URLs).

---

## 2. Five Isolated Test Identities
Create **5 completely separate** accounts (distinct email/phone & Firebase Auth UIDs). Never switch one user's identity to impersonate another account.

| Account | Role | How Onboarded | Initial Privileges |
|---|---|---|---|
| **Tester 1 (`cust.test@...`)** | Individual Customer | Self-registers via Flutter Onboarding / OTP -> Selects `Individual Customer` (`customer`) -> `complete_user_onboarding` RPC | Creates requirements, bookings, payments, reviews, complaints |
| **Tester 2 (`worker.test@...`)** | Specialist / Worker | Self-registers via Flutter -> Selects `Specialist / Worker` (`worker`) -> `complete_user_onboarding` RPC | Completes trade profile, uploads NID & certificates, bids/accepts jobs, joins team, submits deliverables, requests payout |
| **Tester 3 (`biz.test@...`)** | Business / Organization Client | Self-registers via Flutter -> Selects `Business / Corporate Client` (`business`) -> `complete_user_onboarding` RPC | Creates corporate profile, creates turnkey projects (`CreateProjectDialog`), funds milestones, reviews/disputes work |
| **Tester 4 (`lead.test@...`)** | Team Leader | Self-registers as Worker (`worker`), verified by Admin, then assigned `is_team_leader = true` on a project squad by Admin Web `/teams` or project creator | Views assigned project squad, creates/assigns tasks on `/team/assign-task` & `TaskBoardScreen`, reviews worker deliverables, escalates disputes |
| **Tester 5 (`admin.test@...`)** | Admin (Branch Manager / Company Admin) | Bootstrapped or invited by Primary Super Admin via `/admins` Invitation + Step-Up MFA activation (never self-assigned from Flutter) | Operates Admin Web `/dashboard`, `/verifications`, `/bookings`, `/teams`, `/disputes`, `/finance`, `/notifications`, `/security`, `/releases` |

---

## 3. End-to-End First-Time User Journeys (When Live Database Is Ready)

### A. Customer First-Time Journey
1. Install fresh app -> land on Welcome/Login with clean empty `LocalCacheService`.
2. Sign up as **Tester 1** via OTP / email -> verify OTP -> complete profile + Location (`EditDetailedProfileScreen` + `AddressEditorSheet`).
3. Select **Customer** on `RoleSelectionScreen` -> confirm `complete_user_onboarding` assigns `'customer'` mode cleanly and routes to Customer Dashboard with 0 active orders empty state.
4. Post a quick requirement (`Simple`), discover a verified specialist on Live Feed / Service Discovery, place booking -> confirm **Tester 2** sees the request.
5. Pay via checkout / simulate payment (`Option A`: 85% worker pool / 15% SKAVIA fee split), track OTP/Timeline, mark complete, submit rating & review (`submit_worker_review` RPC updates `rating_average` & `total_reviews`).
6. File a test complaint on `BookingTimelineScreen` -> confirm Admin Web `/disputes` surfaces it immediately.

### B. Worker First-Time Journey
1. Register **Tester 2** separately -> select **Worker** -> complete `WorkerEditProfileScreen` (hourly rate `0 < rate <= 50000`, experience `0..60`, service branch & zone, skills).
2. Upload real front & back Smart NID photos (`10` or `17` digits) on `NidVerificationScreen` + upload a real trade certificate image on `PortfolioManagementScreen`.
3. Confirm Admin Web `/verifications` shows **Tester 2**'s pending NID & certificate items, inspect private signed 60s preview, approve both.
4. Confirm **Tester 2** receives live jobs/feed posts, submits bid/proposal on a `Simple` requirement (`post_bids`), receives hiring assignment, completes job, checks `WorkerEarningsScreen` & requests payout (`payouts`), confirms payout appears in Admin Web `/finance`.

### C. Business Client & Turnkey Team Leader Journey
1. Register **Tester 3** (`Business`) -> enter company name & trade license -> open **Create Project** modal (`CreateProjectDialog`) -> create turnkey project + milestone budget split.
2. As **Tester 5 (Admin)** in `/teams`, assemble delivery squad adding **Tester 4** (`is_team_leader = true`, pool %) and **Tester 2** (`Specialist`, pool %), summing strictly to `100%` of the 85% worker pool.
3. Log in as **Tester 4 (Team Leader)** in Flutter -> open `ProjectDashboardScreen` -> create/assign task in `AssignTaskScreen` -> switch to **Tester 2** -> submit task deliverable proof -> switch back to **Tester 4** / **Tester 3** -> review deliverable (request revision OR verify), submit project milestone, test escalation to `/complaint/submit`.
4. Confirm **Tester 5 (Admin)** can inspect and update task statuses from Admin Web `/teams`, mediate disputes & refund recommendations from `/disputes`, and queue/approve maker-checker refunds and payouts from `/finance`.

### D. Admin Governance & Security Journey
1. Attempt visiting `/api/admin/*` as **Tester 1/2/3/4** -> confirm `401`/`403` blocked + recorded in `admin_login_events`.
2. Attempt `POST /api/admin/notifications` or `/finance/approvals` PATCH with expired step-up -> confirm `401 STEP_UP_REQUIRED`, verify step-up, resend, confirm notification arrives in Flutter `NotificationCenterScreen` and audit entry appears in `/security`.

---

## 4. Multi-Account Isolation Checklist
- [ ] **Account Switching Cleanliness:** Log out of **Tester 1**, log into **Tester 2** -> confirm **zero** cached profile/draft/portfolio/availability/notifications from **Tester 1** appear.
- [ ] **Privilege Separation:** Customer/Worker/Business cannot call `complete_user_onboarding` with any admin role; PostgreSQL RPC rejects invalid role values.
- [ ] **Task & Milestone Privacy:** Uninvolved Customer or external Worker cannot view `tasks` or `project_milestones` for **Tester 3**'s project (`12_phase6_integration_and_onboarding_parity.sql` participant RLS).
- [ ] **Chat, Payment & Profile Privacy:** Only matched participants see direct `chats`/`messages` threads and `payments` invoices; NID privacy settings merge instead of overwriting existing flags.
- [ ] **Branch Manager Isolation (Admin Web):** A branch-scoped admin cannot inspect/mutate workers, bookings, verifications, or disputes outside assigned branches.

---

## 5. Safe Test Data Reset Procedure (Test Environment Only)
**Do NOT execute on live staging/production during Phase 6.** Only use on an isolated local/test Supabase instance after explicit operator confirmation:

```sql
BEGIN;
SET LOCAL skavia.allow_test_reset = 'YES_TEST_ENV_ONLY';
\i supabase/scripts/reset_test_data.sql
COMMIT;
```

Safety guarantees enforced inside [`supabase/scripts/reset_test_data.sql`](../../supabase/scripts/reset_test_data.sql):
- Refuses execution unless session variable `skavia.allow_test_reset` is explicitly `'YES_TEST_ENV_ONLY'`.
- Preserves static taxonomy (`branches`, `categories`, `services`, `skills`), RBAC (`roles`, `permissions`, `role_permissions`), `admin_profiles`, `admin_roles`, `system_settings`, and `app_releases`.
- Deletes only non-admin domain test records while leaving admin audit trail & privileged admin accounts untouched.

---

## 6. Pending Database Deployment Dependencies
Before live end-to-end QA on staging/production Supabase, apply all migrations in [`supabase_schema.sql`](../../supabase/migrations/20261204000011_functions_and_triggers.sql), specifically including the newly prepared:
1. [`supabase/schema/12_phase6_integration_and_onboarding_parity.sql`](../../supabase/migrations/20261204000012_indexes_and_rls_policies.sql):
   - Adds `worker_profiles.years_experience`, `service_requests.completed_at`, `payments.gateway_name`, `team_members.joined_at`, `admin_profiles.recovery_codes_hashes`, `admin_profiles.recovery_codes_generated_at`, task deliverable/escalation columns, and milestone submission/revision columns.
   - Expands `chk_admin_login_events_outcome` for new security/passkey outcomes.
   - Creates `post_comments`, `post_likes`, `post_bids` with `skavia_uid()` RLS policies and participant RLS on `tasks` & `project_milestones`.
   - Deploys `SECURITY DEFINER` RPCs: `complete_user_onboarding`, `accept_requirement_bid`, `submit_task_deliverable`, `review_project_task`, `submit_project_milestone`, `submit_worker_review`.
   - Seeds the 45 Admin RBAC `permissions` & `role_permissions`.
2. Ensure private storage buckets (`verifications`, `certificates`, `portfolios`, `task-submissions`, `chat-attachments`) exist with corresponding `storage.objects` policies.
