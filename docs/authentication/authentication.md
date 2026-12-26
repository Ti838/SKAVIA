# Authentication

Firebase Auth holds the accounts. Its user ID is used in the app, the portals and the database.

## App

| Method | How it works |
| --- | --- |
| Email and password | Firebase |
| Google | Google Sign-In on phones, the website's `/desktop-auth` page on computers |
| Code by email or SMS | The website sends a 6-digit code. It lasts 5 minutes and is stored as a hash. SMS needs a provider |

After sign-in the app calls `sync-firebase-auth`, and Supabase accepts the Firebase token on later requests. A new person chooses customer, worker or business. The database function that stores this choice refuses admin roles.

The app can be locked with a fingerprint, face or device PIN. Signing out clears local session data. A person can end the session of another device from the app.

## Admin portals

1. The owner or an admin with `admin.invite` sends an invitation. Its link works once and expires, by default after 24 hours.
2. The invited person signs in with the invited email address and activates the account.
3. Afterwards they sign in on the page for their role, with a password or with the Google account of the registered address. An address that was not invited is refused.
4. The server sets the `skavia_admin_session` cookie. It is signed, HTTP-only, and tied to a session row that can be ended.

### Extra confirmation

Actions that involve money, accounts, releases or settings ask for a passkey. The confirmation lasts 10 minutes. Recovery codes, shown once and stored as hashes, work when a passkey is lost.

The owner account is fixed by `PRIMARY_SUPER_ADMIN_UID`. Its sign-in rules are stricter than those of assigned admins, and no one can suspend or demote it in the portal.

## Staff portal

Staff are invited from the HR page, activate at `/staff-activate` and sign in at `/staff-login`. They have a separate session and separate permissions.

## Code

| Topic | Location |
| --- | --- |
| App sign-in | `lib/features/authentication/` |
| Token check | `admin-web/src/server/auth/firebase-jwt.ts` |
| Admin session | `admin-web/src/server/auth/session.ts`, `issue-session.ts` |
| Passkeys | `admin-web/src/server/auth/webauthn.ts` |
| Codes | `admin-web/src/server/services/sms-otp.ts` |
