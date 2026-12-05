# SKAVIA — Staff Account Creation Audit

**Requirement Audited:** Restricted, invite-only Internal Staff account creation (`Super Admin / Authorized HR -> Candidate -> Staff Invitation -> Department/Designation/Branch/Role -> Email Verification -> Password Set -> Unique Staff ID (e.g. SKV-STF-00001) -> Staff Portal Login`), strictly separate from Marketplace Customer & Worker self-registration.

## 1. Feature Classification Matrix

| Step / Control | Classification | Observed Codebase Evidence |
|---|---|---|
| **Public Self-Registration Block for Internal Roles** | **IMPLEMENTED AND VERIFIED** | `complete_user_onboarding` (`20261204000011:203-333`) restricts `p_role_mode` to `'customer' \| 'business' \| 'worker'`; `user_roles` client writes blocked (`20261204000012:181-183`). |
| **Internal Staff Account Type & `staff_profiles` Table** | **NOT IMPLEMENTED** | Only `admin_profiles` (`Super Admin`, `Company Admin`, `Branch Manager`) and `worker_profiles` (`Worker`) exist. Zero internal non-admin staff records exist. |
| **HR-Initiated Candidate-to-Staff Invitation Workflow** | **NOT IMPLEMENTED** | Only `admin_invitations` (`Company Admin` / `Branch Manager`) exists (`20261204000004:67-97`); no candidate linkage, no department/designation fields. |
| **Backend Unique Staff ID Generator (`SKV-STF-*`)** | **NOT IMPLEMENTED** | Zero `staff_code` / `employee_id` sequence or column exists in migrations or stores. |
| **Dedicated Staff Registration, Password Set & Portal Login** | **NOT IMPLEMENTED** | `/activate` (`ActivateInvitationScreen.tsx`) handles Admin invitations only; `/login` accepts only active Admin roles via `POST /api/admin/auth/session`. |
| **Staff Profile Fields (Dept, Designation, Reporting Manager, Joining Date, Account Status)** | **NOT IMPLEMENTED** | Absent from `users`, `admin_profiles`, and `contracts.ts`. |
