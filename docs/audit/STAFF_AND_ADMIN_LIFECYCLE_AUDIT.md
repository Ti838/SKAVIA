# SKAVIA — Staff & Admin Lifecycle Audit

## 1. Administrator Lifecycle (`IMPLEMENTED WITH GAPS`)
`admin_invitations.status` (`20261204000004:76-78`):
`Draft` -> `Invited` -> `Delivered` -> `Opened` -> `SetupInProgress` -> `PendingApproval` (or immediate `Active`) -> `Active` -> `Suspended` / `Revoked` / `Expired`.

**Verified Defects:**
1. Concurrent activation can race `SetupInProgress` due to non-atomic `updateInvitationState` (`invitations-store.ts:157-162`).
2. `hydrateInvitations()` (`invitations-store.ts:30-32`) turns `PendingApproval` into `Expired` once `expires_at` passes, breaking Super Admin `/approve`.
3. `activateInvitedAdmin()` (`invitations-store.ts:207-215`) resets `admin_profiles.permission_version` to `1` on upsert.
4. `revokeSession` & `updateAdminPermissions` suspension (`identity-store.ts:369,598`) set `revoked_at` without setting `is_revoked = true`.

## 2. Internal Staff Lifecycle (`NOT IMPLEMENTED`)
The required 8-state Employee Lifecycle (`INVITED`, `INVITATION_ACCEPTED`, `ONBOARDING_PENDING`, `ACTIVE`, `ON_LEAVE`, `SUSPENDED`, `RESIGNED`, `TERMINATED`) does **not** exist in any database table, enum, API, or UI screen. Offboarding workflows (access revocation, manager reassignment, document archival) do not exist for internal staff.

## 3. Marketplace Account Lifecycle (`IMPLEMENTED`)
`users.account_status` (`active`, `deactivated`, `deletion_requested`) & `users.status` (`Active`, `Suspended`, `Deactivated`) exist cleanly (`record_self_account_lifecycle_event`, `updateWorker`, `updateCustomer`), except `/api/public/portal` omits checking `users.status` / `account_status` on Firebase-authenticated web portal calls.
