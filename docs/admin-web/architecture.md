# Website and portals

`admin-web/` is one Next.js 15 application with four surfaces.

| Surface | Sign-in page | Home |
| --- | --- | --- |
| Public website | None | `/` |
| Super Admin | `/super-admin-login` | `/super-admin` |
| Company Admin | `/company-admin-login` | `/company-admin` |
| Branch Manager | `/branch-manager-login` | `/branch-manager` |
| Staff | `/staff-login` | `/staff` |

`/login` is a shared admin sign-in. `/activate` and `/staff-activate` accept invitations. `/hr` is open to admins with HR permission and to HR staff.

## Folders in `src/`

| Folder | Contents |
| --- | --- |
| `app/(public)` | Public pages |
| `app/(auth)` | Sign-in and invitation pages |
| `app/(portal)` | Admin pages inside the shared frame |
| `app/(staff-portal)` | Staff and HR pages |
| `app/api` | Server API. See the [reference](../api/api-reference.md) |
| `features/<area>` | `<Name>Screen.tsx` for layout, `use-<name>.ts` for data and actions, `components/` for parts |
| `components/` | Shared frame, tables, dialogs, badges |
| `lib/contracts/` | Zod schemas, roles and permissions, one file per area |
| `lib/types/` | Data shapes sent to the browser |
| `lib/commission.ts` | The 15% and 85% split used by the interface |
| `server/auth/` | Firebase token check, sessions, passkeys, permissions |
| `server/http/` | `withAdminRoute` and origin checks |
| `server/db/` | Record types, the repository interface and one store per area |
| `server/services/` | Email and SMS codes |
| `server/releases/` | APK and installer checks, public release data |
| `server/finance/`, `server/payments/` | Documents, exports, refunds, payouts |

## How a request is protected

1. `middleware.ts` separates the surfaces by host name when separate domains are configured.
2. `withAdminRoute` checks the signed session cookie and the matching row in `user_sessions`.
3. It checks that the person is assigned to the workspace the route belongs to.
4. It checks the permission, the branch, and a recent passkey confirmation where needed.
5. A refused attempt is written to the audit log.

Hiding a button is not protection. Every route checks again on the server.

## Data

`getAdminRepository()` returns the Supabase store in production and an in-memory store in tests. `db/must-succeed.ts` turns a refused database change into an error, so a screen never shows an unsaved change as saved.

## Rules

- No AI features or AI services. `tests/unit/zero-ai-on-web.test.ts` enforces this.
- No invented numbers. A page shows real data or an empty state.
- Public text is written in English and Bengali.
