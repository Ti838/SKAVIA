# SKAVIA API Reference

This is a route-family guide, not a generated OpenAPI contract. Read the
individual route handler and its tests for the exact payload, permission, and
error contract; authorization requirements vary by endpoint.

## Next.js API routes

### Administrative routes: `/api/admin/*`

Admin route families cover dashboards, admins and invitations, branches,
bookings, customers, workers and verification, services, disputes, finance,
reports, notifications, releases, and security. Most protected handlers use
the shared admin-route authorization helpers to verify the admin session and
enforce endpoint permissions and branch scope. Sensitive operations may also
require step-up verification or maker-checker approval.

Do not treat the `/api/admin/*` prefix or a hidden UI link as authorization.
Review each route's handler and tests before relying on its role, permission,
branch-isolation, or step-up behavior. A full endpoint-by-endpoint authorization
matrix remains an audit task.

### Staff & HR routes: `/api/staff/*` and `/api/hr/overview`

All internal staff operations authenticate via verified Firebase ID tokens
exchanged for signed `skavia_staff_session` cookies (`/api/staff/auth/login`)
and enforce explicit `staff_permission_assignments` (`staff.self`,
`hr.directory.view`, `hr.recruitment.manage`, `hr.leave.manage`,
`hr.staff.manage`). Customer, Worker, Business Client, and Team Leader
operational workflows run exclusively in the Flutter mobile application via
Supabase PostgREST/RLS and Edge Functions.

Mobile marketplace discovery uses the public `marketplace_public_profiles`
view, while the service catalog uses `published_services`. These are
intentionally public projections: the former returns active worker display
profiles, and the latter returns published offerings while masking prices that
are not public. Anonymous direct reads from the `worker_profiles` base table
are revoked; do not broaden either view without reviewing its selected columns
and filters.

### Invitation routes

- `POST /api/admin/invitations` creates an administrative invitation.
- `/api/admin/invitations/[id]` manages an existing invitation according to
  the caller's permissions.
- `GET /api/public/invitations/verify` validates an invitation token.
- `POST /api/public/invitations/activate` checks the stored expiry and uses the
  atomic activation database operation.

When email delivery fails, invitation creation preserves a manual activation
link and reports delivery failure rather than claiming successful delivery.

### Other public routes

- `/api/health` reports service and database health without returning
  credentials.
- `/api/public/webhooks/email` verifies the configured provider signature
  before processing supported Resend or Brevo delivery events.
- `/api/public/distribution` and `/api/public/app-update` expose public app
  release metadata and update information.
- `/api/public/contact` accepts public inquiries.
- `/api/public/platform-stats` provides the public branch, catalog, and
  platform snapshot.

## Supabase Edge Functions

The source tree contains `analyze-requirement`,
`create-sslcommerz-session`, `verify-sslcommerz-ipn`,
`send-push-notification`, and `sync-firebase-auth`. Their deployed versions and runtime secrets are
environment-specific; inspect the Supabase deployment state before describing
them as live or available. Current payment, refund, payout, and push behavior
must be verified against both the function source and the configured provider
before a production workflow is claimed as end-to-end.
