# SKAVIA — Administrator Management Audit

**Audited Code Paths:** `admin-web/src/app/api/admin/admins/**`, `admin-web/src/app/api/admin/invitations/**`, `admin-web/src/features/admins/AdminsScreen.tsx`, `admin-web/src/server/db/stores/identity-store.ts`, `admin-web/src/server/auth/rbac.ts`.

## 1. Feature Classification

| Requirement | Classification | Evidence & Findings |
|---|---|---|
| **Invite Administrators via Email** | **PARTIALLY IMPLEMENTED** | `POST /api/admin/invitations` enforces `requirePrimarySuperAdmin: true` & Step-Up; blocked for email dispatch when SMTP/Resend unconfigured (`NotConfigured` state). |
| **Assign Approved Roles Only (`Company Admin`, `Branch Manager`)** | **IMPLEMENTED AND VERIFIED** | DB `CHECK` (`20261204000004:71`) & `INVITABLE_ADMIN_ROLES` exclude `'Super Admin'`. |
| **Configure Fine-Grained Overrides (`ALLOW` / `DENY`)** | **IMPLEMENTED AND VERIFIED** | `user_permission_overrides` managed in `PATCH /api/admin/admins/[id]` + `AdminsScreen.tsx`, validated against `PERMISSION_KEYS`. **Gap:** `AdminInvitePanel.tsx` doesn't expose initial `permissionProfile` selection despite schema support (`contracts.ts:170-177`). |
| **Assign Company or Branch Scope** | **PARTIALLY IMPLEMENTED** | `admin_branch_assignments` enforced at activation; `POST /api/admin/invitations` omits DB existence check on `branchIds`. |
| **View Admin Status, Login History & Revoke Invitations** | **IMPLEMENTED AND VERIFIED** | `AdminsScreen.tsx` displays active/suspended admins, invitations (`Pending`, `Active`, `Expired`, `Revoked`), revoke action, and `/security` lists `admin_login_events`. |
| **Suspend / Deactivate Administrators & Revoke Sessions** | **IMPLEMENTED WITH BUG** | `PATCH /api/admin/admins/[id]` enforces `disallowSelfAction` + `assertNotPrimarySuperAdminMutation`, sets `users.status = 'Suspended'`, bumps `permission_version`, and sets `revoked_at`, **but fails to set `user_sessions.is_revoked = true`** and `user_sessions` RLS permits direct PostgREST tamper if user calls Supabase directly with Firebase JWT. |
| **Prevent Self-Privilege Escalation** | **IMPLEMENTED AND VERIFIED** | `user_roles` & `user_permission_overrides` deny all client writes; API checks `requirePrimarySuperAdmin` + `disallowSelfAction`. |
| **Review Permission Change Audit Trail** | **IMPLEMENTED AND VERIFIED** | `admin.permissions.updated` logged to immutable `audit_logs` (`admins/[id]/route.ts`). |
