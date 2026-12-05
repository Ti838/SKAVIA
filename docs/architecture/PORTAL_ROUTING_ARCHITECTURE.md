# SKAVIA — Portal Routing & Isolation Architecture (Current vs. Proposed)

**Domain Policy Verified:** No custom `skavia.com` / `.app` domain is owned or configured (`NEXT_PUBLIC_PUBLIC_HOST`, `NEXT_PUBLIC_ADMIN_HOST`, `NEXT_PUBLIC_SUPERADMIN_HOST` are optional/unset; active Vercel deployment is `https://skavia-bd.vercel.app`). All portals must use isolated route-based URLs until custom DNS is acquired.

## 1. Current Routing Topology (`admin-web/src/app` + `middleware.ts`)

```
Public Marketing ((public)/layout.tsx)
  ├── /, /about, /business, /contact, /download, /experience, /faq, /how-it-works
  ├── /branches/home, /branches/technical, /services-catalog/[slug], /specialists, /terms, /privacy

Unisolated User Portals ((user-portal)/layout.tsx — NO server auth/role check!)
  ├── /customer-portal    ──┐
  ├── /business-portal    ──┼──► Shared /api/public/portal (returns ALL datasets; no role/Active check!)
  └── /worker-console     ──┘

Shared Auth Entry ((auth)/*)
  ├── /login (Admin Web Cookie Login)
  ├── /activate (Admin Invitation Activation)
  └── /access-denied

Admin Portal ((portal)/layout.tsx — Global admin cookie check only; NO per-page role check!)
  ├── /admins, /security, /releases        (Super Admin pages; /api/admin/security/* missing primarySuperAdmin!)
  ├── /dashboard, /bookings, /branches, /customers, /disputes, /finance, /reports, /services, /settings, /teams, /verifications, /workers
  └── /notifications                       (MISSING from middleware ADMIN_ROUTES_PREFIXES & robots.ts!)
```

## 2. Target Separated Portal Architecture (Proposed for Phase C Approval)
- **Centralized Auth & Split Entry Points:** Shared Firebase Auth + server session verification backed by dedicated route groups and login entries, with strict server-side layout/page RBAC + PostgreSQL RLS:
  - **Marketplace User Portals:** `/customer` (+ legacy alias `/customer-portal`), `/worker` (+ `/worker-console`), `/business` (portal separated from public marketing `/solutions/business` or `/business-portal`), `/team-leader` -> dedicated `/portal-login` entry + strict role-scoped `/api/portal/{customer,worker,business,team-leader}` routes.
  - **Administrative Portals:** `/super-admin`, `/company-admin`, `/branch-manager`, `/system-admin` -> `/login` with mandatory server-side per-role layout + API checks + `requirePrimarySuperAdmin` on all `/api/admin/security/*`.
  - **Department & Internal Staff Portals:** `/staff`, `/hr`, `/finance`, `/support` -> dedicated internal staff login & permission-scoped server layouts (strictly separated from Marketplace Workers and from Admin elevation).
