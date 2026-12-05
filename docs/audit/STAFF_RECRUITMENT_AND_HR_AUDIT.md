# SKAVIA — Internal Staff Recruitment & HR Audit

**Core Requirement Checked:** Strict separation of (1) Marketplace Customers, (2) Marketplace Workers (`worker_profiles`), and (3) SKAVIA Internal Employees/Staff.

## 1. Comprehensive Codebase & Schema Scan Result
Searched all 18 SQL migrations (`supabase/migrations/`), `admin-web/src/`, and `lib/` for: `staff`, `employee`, `hr`, `department`, `recruitment`, `candidate`, `applicant`, `job_post`, `resume`, `interview`, `offer`, `onboarding`, `attendance`, `leave`, `schedule`, `offboarding`, `resign`, `announcement`, and `payroll`.

- **Marketplace vs. Admin Isolation (Verified):**
  - `public.customer_profiles`, `organization_profiles`, `organization_members` (`20261204000005`): External client entities only.
  - `public.worker_profiles`, `worker_skills`, `portfolio_items`, `certificates`, `availability_slots`, `worker_earnings`, `payout_requests`: Marketplace skilled service workers only.
  - `public.admin_profiles` (`20261204000004:36-54`): Strictly IAM/security table (`is_primary_super_admin`, `login_username`, `mfa_enforced`, `passkey_enrolled`, `registered_devices`, `recovery_codes_hashes`, `permission_version`, `last_step_up_at`, `suspended_*`). Contains **zero HR/employee fields**.
  - `public.admin_branch_assignments` (`20261204000004:56-65`): Scopes admins to the 8 marketplace service verticals (`branches`), not internal corporate HR departments.

## 2. Recruitment, Staff Profile & HR Feature Status Matrix

| Module / Capability | Classification | Observed Evidence |
|---|---|---|
| **Job Creation, Descriptions, Dept/Branch Tags, Publication** | **NOT IMPLEMENTED** | Only marketplace customer `requirements` exist (`20261204000006`). No internal HR `job_postings`. |
| **Candidate Application, Profile & Resume/CV Upload** | **NOT IMPLEMENTED** | Zero candidate/applicant tables or HR storage buckets (`candidate` only refers to marketplace worker match results). |
| **Application Review, Shortlisting, Interviews, Offer Management** | **NOT IMPLEMENTED** | Zero implementation across DB, Admin Web, or Flutter. |
| **Employee Profiles, Unique Staff ID (`SKV-STF-*`), Reporting Manager** | **NOT IMPLEMENTED** | No `staff_profiles` or `employees` table; no staff ID generator. |
| **Internal Departments (`HR`, `Finance`, `Customer Support`, `Operations`, `Tech Support`)** | **NOT IMPLEMENTED** | Only 8 trade service branches (`HOME`, `TECH`, `AGRI`, `LOGI`, `DIGI`, `BIZ`, `CONS`, `EVNT`). Note permission key `branch.staff.assign` (`seed.sql:62`) only assigns `Branch Manager` to `branches.manager_id` (`branches/[id]/route.ts:19`). |
| **Staff Onboarding Checklist & Lifecycle (`INVITED -> ... -> TERMINATED`)** | **NOT IMPLEMENTED** | Only `admin_invitations` (`Draft -> Active`) and marketplace onboarding (`complete_user_onboarding`) exist. |
| **Attendance, Leave Requests, Leave Approval, Work Schedules** | **NOT IMPLEMENTED** | `availability_slots` & `worker_weekly_schedule_selector.dart` belong strictly to marketplace Workers. |
| **Staff Performance Records, Internal Announcements, Staff Documents** | **NOT IMPLEMENTED** | Notifications page broadcast uses copy `'System Announcement'` for marketplace users only (`NotificationsScreen.tsx:189`). |
| **Resignation, Payroll, Offboarding, Staff Account Suspension** | **NOT IMPLEMENTED** | Suspension/deactivation exists only for marketplace `users` and `admin_profiles`. |
