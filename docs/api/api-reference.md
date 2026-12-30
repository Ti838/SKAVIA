# API reference

The server API is part of `admin-web`, under `src/app/api`. It has 132 handlers. Edge functions and database functions are listed in the [backend overview](../backend/overview.md).

## Conventions

- Requests and answers are JSON, except file downloads.
- **Firebase token:** send `Authorization: Bearer <Firebase ID token>`.
- **Admin session** and **Staff session:** a signed cookie set at sign-in.
- Input is checked with the Zod schemas in `src/lib/contracts` or in the route.
- Admin errors look like `{ "error": { "code": "...", "message": "...", "correlationId": "..." } }`. The same ID appears in the server log.

| Status | Meaning |
| --- | --- |
| 400 | The input is not valid |
| 401 | Not signed in, or a passkey confirmation is needed |
| 403 | Not allowed |
| 404 | Not found |
| 409 | The record changed or is in the wrong state |
| 429 | Too many requests |
| 503 | A needed service is not set up or cannot be reached |

A route with several permissions checks the one that fits the action. Admin routes also need the matching workspace.

## Admin

| Method | Path | Access | Permission | Passkey |
| --- | --- | --- | --- | --- |
| GET | `/api/admin/admins` | Admin session | `admin.view` |  |
| POST | `/api/admin/admins` | Admin session | `admin.create` | Yes |
| PATCH | `/api/admin/admins/[id]` | Admin session | `admin.view`, `admin.suspend`, `admin.permission.update` | Yes |
| GET | `/api/admin/auth/bootstrap` | None |  |  |
| POST | `/api/admin/auth/bootstrap` | Firebase token |  |  |
| POST | `/api/admin/auth/logout` | None |  |  |
| POST | `/api/admin/auth/passkey/auth-options` | None |  |  |
| POST | `/api/admin/auth/passkey/auth-verify` | None |  |  |
| GET | `/api/admin/auth/passkey/credentials` | Admin session |  |  |
| DELETE | `/api/admin/auth/passkey/credentials/[id]` | Admin session |  | Yes |
| POST | `/api/admin/auth/passkey/register-options` | Admin session |  |  |
| POST | `/api/admin/auth/passkey/register-verify` | Admin session |  |  |
| GET | `/api/admin/auth/recovery` | Admin session |  |  |
| POST | `/api/admin/auth/recovery` | Admin session |  | Yes |
| PUT | `/api/admin/auth/recovery` | Admin session |  |  |
| POST | `/api/admin/auth/resolve-identifier` | None |  |  |
| GET | `/api/admin/auth/session` | Admin session |  |  |
| POST | `/api/admin/auth/session` | Firebase token |  |  |
| DELETE | `/api/admin/auth/sessions` | Admin session |  |  |
| GET | `/api/admin/auth/sessions` | Admin session |  |  |
| POST | `/api/admin/auth/step-up` | Admin session |  |  |
| GET | `/api/admin/bookings` | Admin session | `booking.view` |  |
| PATCH | `/api/admin/bookings/[id]` | Admin session | `booking.manage` |  |
| GET | `/api/admin/branches` | Admin session | `branch.view` |  |
| POST | `/api/admin/branches` | Admin session | `branch.manage` | Yes |
| PATCH | `/api/admin/branches/[id]` | Admin session | `branch.manage`, `branch.staff.assign` | Yes |
| GET | `/api/admin/customers` | Admin session | `customer.view` |  |
| PATCH | `/api/admin/customers/[id]` | Admin session | `customer.suspend`, `customer.update` |  |
| GET | `/api/admin/organizations` | Admin session | `customer.view` |  |
| PATCH | `/api/admin/organizations/[id]` | Admin session | `customer.suspend`, `customer.update` | Passkey / Step-up |
| GET | `/api/admin/dashboard` | Admin session | `branch.analytics.view` |  |
| GET | `/api/admin/disputes` | Admin session | `dispute.view` |  |
| POST | `/api/admin/disputes/[id]/resolve` | Admin session | `dispute.resolve` | Yes |
| GET | `/api/admin/finance` | Admin session | `payment.view` |  |
| GET | `/api/admin/finance/accounting` | Admin session | `payment.view` |  |
| PATCH | `/api/admin/finance/approvals` | Admin session | `payment.view` | Yes |
| POST | `/api/admin/finance/approvals` | Admin session | `payment.view` | Yes |
| GET | `/api/admin/finance/commissions` | Admin session | `payment.view` |  |
| POST | `/api/admin/finance/commissions` | Admin session | `payout.approve` | Yes |
| GET | `/api/admin/finance/documents` | Admin session | `payment.view` |  |
| POST | `/api/admin/finance/documents` | Admin session | `report.view` | Yes |
| GET | `/api/admin/finance/documents/[id]` | Admin session | `payment.view` |  |
| POST | `/api/admin/finance/documents/[id]` | Admin session | `payment.view` |  |
| GET | `/api/admin/finance/expenses` | Admin session | `payment.view` |  |
| POST | `/api/admin/finance/expenses` | Admin session | `payout.request` | Yes |
| POST | `/api/admin/finance/expenses/[id]/action` | Admin session | `payout.approve` | Yes |
| GET | `/api/admin/finance/exports` | Admin session | `payment.view` |  |
| POST | `/api/admin/finance/payouts/[id]/settle` | Admin session | `payout.approve` | Yes |
| POST | `/api/admin/finance/reconcile` | Admin session | `payout.approve` | Yes |
| POST | `/api/admin/finance/refunds/[id]/reconcile` | Admin session | `payment.refund.approve` | Yes |
| POST | `/api/admin/finance/requests/archive` | Admin session | `payment.view` | Yes |
| GET | `/api/admin/invitations` | Admin session | `admin.view` |  |
| POST | `/api/admin/invitations` | Admin session | `admin.invite` | Yes |
| POST | `/api/admin/invitations/[id]` | Admin session | `admin.invite` | Yes |
| GET | `/api/admin/legal/policies` | Admin session | `system.settings.manage` | Yes |
| POST | `/api/admin/legal/policies` | Admin session | `system.settings.manage` | Yes |
| PATCH | `/api/admin/legal/policies/[id]` | Admin session | `system.settings.manage` | Yes |
| GET | `/api/admin/messages` | Super or Company Admin session | `complaint.view` |  |
| GET | `/api/admin/messages/[id]` | Super or Company Admin session | `complaint.view` |  |
| PATCH | `/api/admin/messages/[id]` | Super or Company Admin session | `complaint.view` |  |
| POST | `/api/admin/messages/[id]` | Super or Company Admin session | `complaint.manage` |  |
| GET | `/api/admin/notifications` | Admin session | `system.settings.manage` |  |
| POST | `/api/admin/notifications` | Admin session | `system.settings.manage` | Yes |
| GET | `/api/admin/releases` | Admin session | `release.view` |  |
| POST | `/api/admin/releases` | Admin session | `release.manage` | Yes |
| DELETE | `/api/admin/releases/[releaseId]` | Admin session | `release.manage` | Yes |
| POST | `/api/admin/releases/[releaseId]/action` | Admin session | `release.manage`, `release.publish` | Yes |
| GET | `/api/admin/releases/github-latest` | Admin session | `release.view` |  |
| POST | `/api/admin/releases/inspect` | Admin session | `release.manage` | Yes |
| GET | `/api/admin/releases/readiness` | Admin session | `release.view` |  |
| POST | `/api/admin/releases/signing-policy` | Admin session | `release.publish` | Yes |
| PUT | `/api/admin/releases/upload-proxy` | Admin session | `release.manage` | Yes |
| POST | `/api/admin/releases/upload-session` | Admin session | `release.manage` | Yes |
| GET | `/api/admin/reports` | Admin session | `report.view`, `payment.view` |  |
| GET | `/api/admin/search` | Admin session | `branch.view` |  |
| GET | `/api/admin/security/audit-logs` | Admin session | `security.audit.view` |  |
| GET | `/api/admin/security/incidents` | Admin session | `security.incident.manage` |  |
| PATCH | `/api/admin/security/incidents` | Admin session | `security.incident.manage` | Yes |
| POST | `/api/admin/security/incidents` | Admin session | `security.incident.manage` | Yes |
| GET | `/api/admin/security/overview` | Admin session | `security.audit.view` |  |
| DELETE | `/api/admin/security/sessions` | Admin session | `security.session.revoke` | Yes |
| GET | `/api/admin/security/sessions` | Admin session | `security.audit.view`, `security.session.revoke` |  |
| GET | `/api/admin/security/settings` | Admin session | `system.backup.view` |  |
| POST | `/api/admin/security/settings` | Admin session | `system.settings.manage` | Yes |
| GET | `/api/admin/services` | Admin session | `service.view` |  |
| POST | `/api/admin/services` | Admin session | `service.view`, `service.branch.manage`, `service.manage`, `pricing.manage` | Yes |
| GET | `/api/admin/support/inquiries` | Admin session | `complaint.view` |  |
| PATCH | `/api/admin/support/inquiries` | Admin session | `complaint.manage` |  |
| GET | `/api/admin/support/tickets` | Admin session | `complaint.view` |  |
| PATCH | `/api/admin/support/tickets/[id]` | Admin session | `complaint.manage` |  |
| POST | `/api/admin/support/tickets/[id]/archive` | Admin session | `complaint.manage` | Yes |
| GET | `/api/admin/teams` | Admin session | `project.team.manage` |  |
| PATCH | `/api/admin/teams` | Admin session | `project.team.manage` |  |
| POST | `/api/admin/teams` | Admin session | `project.team.manage` |  |
| GET | `/api/admin/verifications` | Admin session | `worker.view` |  |
| POST | `/api/admin/verifications/[id]/decision` | Admin session | `worker.verify` |  |
| GET | `/api/admin/verifications/[id]/document` | Admin session | `worker.verify` |  |
| GET | `/api/admin/workers` | Admin session | `worker.view` |  |
| PATCH | `/api/admin/workers/[id]` | Admin session | `worker.view`, `worker.branch.assign`, `worker.suspend` | Yes |

## Staff and HR

| Method | Path | Access | Permission | Passkey |
| --- | --- | --- | --- | --- |
| GET | `/api/hr/overview` | Admin or HR staff session | `staff.self` |  |
| POST | `/api/hr/overview` | Admin or HR staff session | `hr.staff.manage`, `hr.recruitment.manage`, `hr.leave.manage`, `staff.self` |  |
| POST | `/api/staff/auth/login` | Staff session |  |  |
| POST | `/api/staff/auth/logout` | None |  |  |
| GET | `/api/staff/portal` | Staff session | `staff.self` |  |
| POST | `/api/staff/portal` | Staff session | `staff.self` |  |

## Public and app

"None" means the route needs no account. Forms and codes have rate limits. Links and documents are checked by their token.

| Method | Path | Access | Permission | Passkey |
| --- | --- | --- | --- | --- |
| GET | `/api/health` | None |  |  |
| GET | `/api/public/app-update` | None |  |  |
| POST | `/api/public/app-update` | None |  |  |
| POST | `/api/public/auth/email/send-otp` | None |  |  |
| POST | `/api/public/auth/email/verify-otp` | None |  |  |
| POST | `/api/public/auth/phone/send-otp` | None |  |  |
| POST | `/api/public/auth/phone/verify-otp` | None |  |  |
| GET | `/api/public/careers` | None |  |  |
| POST | `/api/public/careers` | None |  |  |
| POST | `/api/public/contact` | None |  |  |
| GET | `/api/public/distribution` | None |  |  |
| GET | `/api/public/documents` | Firebase token |  |  |
| GET | `/api/public/documents/[id]/pdf` | Firebase token |  |  |
| POST | `/api/public/invitations/activate` | Firebase token |  |  |
| GET | `/api/public/invitations/verify` | None |  |  |
| GET | `/api/public/legal/policies` | None |  |  |
| GET | `/api/public/payments/callback` | None |  |  |
| POST | `/api/public/payments/callback` | None |  |  |
| GET | `/api/public/platform-stats` | None |  |  |
| GET | `/api/public/receipts` | Firebase token |  |  |
| GET | `/api/public/receipts/[id]/pdf` | Firebase token |  |  |
| GET | `/api/public/releases/[releaseId]/download` | None |  |  |
| POST | `/api/public/staff-invitations/activate` | Firebase token |  |  |
| GET | `/api/public/staff-invitations/verify` | None |  |  |
| GET | `/api/public/support/tickets` | Firebase token |  |  |
| POST | `/api/public/support/tickets` | Firebase token |  |  |
| POST | `/api/public/support/tickets/[id]` | Firebase token |  |  |
| GET | `/api/public/user/nid-verification` | Firebase token |  |  |
| POST | `/api/public/user/nid-verification` | Firebase token |  |  |
| GET | `/api/public/verify/[token]` | None |  |  |
| POST | `/api/public/webhooks/email` | Provider signature |  |  |
