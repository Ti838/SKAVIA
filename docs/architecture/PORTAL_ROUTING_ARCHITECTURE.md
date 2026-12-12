# SKAVIA Portal Routing & Isolation Architecture

## Current routing

The public website is served from `/` and public content routes such as `/about`,
`/business`, `/branches/*`, `/services-catalog`, `/download`, `/terms`, and
`/privacy`. The active production deployment is
`https://skavia-bd.vercel.app`; admin and marketplace experiences use distinct
routes on the deployment rather than implying unverified custom domains.

Marketplace portals use `/customer-portal`, `/business-portal`, and
`/worker-console`, with `/team-leader` as a separate team-leader experience.
Their shared route-group layout is a UI shell, not the authorization boundary:
`/api/public/portal` verifies the Firebase bearer token, active-account state,
role, and permitted data scope before returning caller-filtered records.

Administrative experiences have distinct entry routes:

| Experience | Login route |
| --- | --- |
| Super Admin | `/super-admin-login` |
| Company Admin | `/company-admin-login` |
| Branch Manager | `/branch-manager-login` |
| Internal Staff / HR | `/staff-login` |

`/login` remains the shared admin login and provides links to the role-specific
entries. `/activate` handles invitation setup. The admin portal uses its
verified admin session and permission-aware APIs; the Staff/HR experience uses
its separate staff authentication and permissions. `/hr` may be reached from
either surface, so its server-side data access must continue to distinguish
admin and staff sessions.

## Security boundaries

- Portal pages and middleware provide routing and presentation; API handlers
  must independently authenticate and authorize every data operation.
- Admin APIs use the shared admin-route authorization helpers and enforce
  role, permission, and branch scope at the server boundary.
- Marketplace API responses are filtered to the authenticated caller's role
  and scope; they are not a shared unrestricted dataset.
- Public mobile discovery uses the narrow `marketplace_public_profiles` and
  `published_services` database views. Anonymous direct reads of the
  `worker_profiles` base table are revoked; authenticated app workflows retain
  their existing table permissions.
- Invitation activation is token-based, expires according to the stored
  invitation record, and uses an atomic database operation for account
  activation.
- Keep public marketing pages, marketplace accounts, administrative accounts,
  and internal Staff/HR identities as separate authorization surfaces.

## Verification notes

The Playwright suite checks the distinct login entries, unauthenticated admin
redirects, selected protected APIs, public-host restrictions, and public
branch rendering. Those checks do not replace a complete route-by-route API
authorization review; production workflows and branch-isolation cases still
require dedicated tests.
