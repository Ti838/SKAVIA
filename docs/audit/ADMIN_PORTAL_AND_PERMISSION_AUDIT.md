# SKAVIA — Admin Portal & Permission Audit (Phase 0)
- **Portals:** Super Admin (`/super-admin`), Company Admin (`/company-admin`), Branch Manager (`/branch-manager`), Staff/HR (`/staff`, `/hr`).
- **Enforcement:** Server-side `requireAdminPortalAccess` in every portal page + API route RBAC/ABAC + branch-level isolation + Maker-Checker dual control on payouts/refunds.
- **Invitations:** Single-use expiring token flow (`/api/admin/invitations` -> email -> `/activate` -> `/api/public/invitations/activate` -> audit log).
- **Mobile Lock:** Flutter `ProtectedAdminRoute` enforces `enforceWebOnlyAdminLock = true` and directs admins to Admin Web.
