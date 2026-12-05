# SKAVIA — Portal URL & Access Isolation Matrix (Post-Remediation)

**Verified Sources:** `admin-web/src/middleware.ts`, `admin-web/src/server/auth/portal-guard.ts`, `admin-web/src/server/auth/staff-session.ts`, `admin-web/src/app/(portal)/**`, `admin-web/src/app/(user-portal)/**`, `admin-web/src/app/(staff-portal)/**`, `admin-web/src/app/(auth)/**`.

| Portal | Route(s) | Login Entry | Server Auth & Scope Enforcement | Verification Status |
|---|---|---|---|---|
| **Customer Portal** | `/customer` & `/customer-portal` | `/portal-login?target=/customer` | Firebase ID Token + `users.status = 'Active'` + strict `?scope=customer` `403` role check in `/api/public/portal` | **IMPLEMENTED & VERIFIED** |
| **Worker Console** | `/worker` & `/worker-console` | `/portal-login?target=/worker` | Firebase ID Token + `Worker` role / `worker_profiles` check in `GET`/`POST /api/public/portal?scope=worker` | **IMPLEMENTED & VERIFIED** |
| **Business Client Portal** | `/business-portal` (`/business` kept public B2B showcase) | `/portal-login?target=/business-portal` | Firebase ID Token + `Business Client` role enforcement + `organization_profiles` privilege trigger (Migration 19) | **IMPLEMENTED & VERIFIED** |
| **Team Leader Portal** | `/team-leader` | `/portal-login?target=/team-leader` | Firebase ID Token + active `team_members.is_team_leader = true` check in `GET`/`PATCH /api/public/team-leader` | **IMPLEMENTED & VERIFIED** |
| **Super Admin Portal** | `/super-admin`, `/admins`, `/security`, `/releases` | `/login` (`superadmin.*` surface) | `requireAdminPortalAccess({ primarySuperAdminOnly: true })` + middleware `403`/`307` on `admin.*` surface + `404` on public host | **IMPLEMENTED & VERIFIED** |
| **Company Admin Portal** | `/company-admin`, `/dashboard`, `/reports`, etc. | `/login` | `requireAdminPortalAccess({ allowedRoles: ['Super Admin', 'Company Admin'], permission: 'analytics.global.view' })` + per-page permission guards | **IMPLEMENTED & VERIFIED** |
| **Branch Manager Portal** | `/branch-manager`, `/bookings`, `/workers`, `/verifications`, `/teams` | `/login` | `requireAdminPortalAccess({ permission: 'branch.analytics.view' })` + SQL branch pre-filtering + cross-branch `403` IDOR checks | **IMPLEMENTED & VERIFIED** |
| **Finance Operations** | `/finance` + `/api/admin/finance/exports` | `/login` | `requireAdminPortalAccess({ permission: 'payment.view' })` + Maker != Checker + Step-Up + formula-safe CSV export | **IMPLEMENTED & VERIFIED** |
| **Support & Helpline Desk** | `/support` | `/login` | `requireAdminPortalAccess({ permission: 'complaint.view' })` + 6-stage `support_tickets` & `contact_inquiries` desk | **IMPLEMENTED & VERIFIED** |
| **System Admin** | `/system-admin`, `/security`, `/notifications`, `/settings` | `/login` | `requireAdminPortalAccess({ primarySuperAdminOnly: true, permission: 'security.audit.view' })` + `/notifications` gated in `middleware.ts` & `robots.ts` | **IMPLEMENTED & VERIFIED** |
| **HR & Recruitment Portal** | `/hr` + `/careers` | `/staff-login` or `/login` | `resolveHrActor()` (Primary Super Admin, `hr.view`/`hr.manage`, or active `HR Manager` staff profile); regular staff & workers denied `403` | **IMPLEMENTED & VERIFIED** |
| **Internal Staff Portal** | `/staff` + `/staff-activate` | `/staff-login` | Dedicated `skavia_staff_session` HMAC cookie validated against live `staff_profiles.employment_status = 'Active'` & `users.status = 'Active'` | **IMPLEMENTED & VERIFIED** |
