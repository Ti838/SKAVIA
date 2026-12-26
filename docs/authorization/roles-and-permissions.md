# Roles and permissions

## Roles

| Role | Where | Scope |
| --- | --- | --- |
| Individual Customer | App | Own bookings, requirements and payments |
| Worker | App | Own profile, assigned jobs and earnings |
| Business Client, Organization | App | Own projects and members |
| Team leader | App | Not an account role. A worker marked as leader of one project team |
| Super Admin | Portal | Everything |
| Company Admin | Portal | All branches, without settings, releases and final approval of money |
| Branch Manager | Portal | Assigned branches only |
| Staff | Staff portal | Own work, plus HR tasks when granted |

Admin roles cannot be chosen in the app. They come only from an invitation.

## Admin permissions

This table was read from a database built from the migrations and seed data.

| Permission | Super Admin | Company Admin | Branch Manager | Passkey |
| --- | --- | --- | --- | --- |
| `admin.create` | Yes |  |  | Yes |
| `admin.invite` | Yes | Yes |  | Yes |
| `admin.permission.update` | Yes |  |  | Yes |
| `admin.suspend` | Yes |  |  | Yes |
| `admin.view` | Yes | Yes |  |  |
| `analytics.global.view` | Yes | Yes |  |  |
| `booking.manage` | Yes | Yes | Yes |  |
| `booking.view` | Yes | Yes | Yes |  |
| `branch.analytics.view` | Yes | Yes | Yes |  |
| `branch.manage` | Yes |  |  | Yes |
| `branch.staff.assign` | Yes |  | Yes | Yes |
| `branch.view` | Yes | Yes | Yes |  |
| `commission.manage` | Yes |  |  | Yes |
| `complaint.manage` | Yes | Yes | Yes |  |
| `complaint.view` | Yes | Yes | Yes |  |
| `customer.suspend` | Yes | Yes |  | Yes |
| `customer.update` | Yes | Yes |  |  |
| `customer.view` | Yes | Yes | Yes |  |
| `dispute.resolve` | Yes | Yes |  | Yes |
| `dispute.view` | Yes | Yes | Yes |  |
| `hr.manage` | Yes | Yes | Yes |  |
| `hr.view` | Yes | Yes | Yes |  |
| `payment.refund.approve` | Yes |  |  | Yes |
| `payment.refund.request` | Yes | Yes |  | Yes |
| `payment.view` | Yes | Yes | Yes |  |
| `payout.approve` | Yes |  |  | Yes |
| `payout.request` | Yes | Yes |  | Yes |
| `payout.view` | Yes | Yes | Yes |  |
| `pricing.manage` | Yes |  |  | Yes |
| `project.team.manage` | Yes | Yes | Yes |  |
| `release.manage` | Yes |  |  | Yes |
| `release.publish` | Yes |  |  | Yes |
| `release.view` | Yes |  |  |  |
| `report.view` | Yes | Yes | Yes |  |
| `security.audit.view` | Yes |  |  | Yes |
| `security.incident.manage` | Yes |  |  | Yes |
| `security.session.revoke` | Yes |  |  | Yes |
| `service.branch.manage` | Yes | Yes | Yes |  |
| `service.manage` | Yes | Yes |  |  |
| `service.view` | Yes | Yes | Yes |  |
| `staff.self` | Yes |  |  |  |
| `system.backup.view` | Yes |  |  |  |
| `system.settings.manage` | Yes |  |  | Yes |
| `worker.availability.view` | Yes | Yes | Yes |  |
| `worker.branch.assign` | Yes | Yes |  |  |
| `worker.suspend` | Yes | Yes | Yes | Yes |
| `worker.verify` | Yes | Yes | Yes |  |
| `worker.view` | Yes | Yes | Yes |  |

**Passkey** means a confirmation from the last 10 minutes is needed. Some single actions ask for it even when the permission alone does not.

## How access is decided

1. The role gives the starting set.
2. The owner can allow or deny single permissions for one person, with an end date if needed. A denial always wins.
3. A Branch Manager's set applies only to assigned branches.
4. Workspaces decide which areas of the portal a person can open. Without the workspace, the permission is not enough.
5. The person who asks for a payout or refund cannot approve it. Admins cannot act on their own account.

## Staff permissions

| Permission | Allows |
| --- | --- |
| `staff.self` | Own attendance, leave, tasks and schedule |
| `hr.directory.view` | See the staff list |
| `hr.recruitment.manage` | Job posts and applications |
| `hr.leave.manage` | Answer leave requests |
| `hr.staff.manage` | Invite and manage staff |

Staff categories such as Customer Support or Finance and Accounts are labels. They do not grant access.

## In the database

Policies limit each person to their own records whatever the app sends. Examples: customers see their own bookings, workers see jobs assigned to them, and only the two people in a chat can read it. See [row-level security](../database/rls-and-privileges.md).

## Change a permission

Update `admin-web/src/lib/contracts/permissions.ts`, the role template in `admin-web/src/server/auth/rbac.ts` and the database through a new migration. `tests/unit/rbac-abac.test.ts` covers the rules.
