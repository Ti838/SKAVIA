# Security

To report a problem, follow [SECURITY.md](../../SECURITY.md).

## Boundaries

| Layer | Protection |
| --- | --- |
| App | Not trusted. Holds public keys only |
| Database | Row-level security on all 114 tables. Triggers stop people from changing status, price, payment and verification fields directly |
| Database functions | Check the caller, use a fixed `search_path`, and are closed to people who should not call them |
| Admin API | Signed session, workspace, permission, branch, passkey for sensitive actions |
| Payments | Confirmed with SSLCommerz by the server, settled once |
| Files | Private storage. Identity documents open through links that last 60 seconds, and each view is logged |
| App updates | Checksum compared by the app, certificate checked by the portal and by Android |

## Secrets

- Secrets live in Vercel, Supabase and GitHub settings and in ignored local files.
- Supabase anon keys, Firebase client keys and `google-services.json` are public by design. Database rules protect the data.
- Run `gitleaks git .` before a release. Add an entry to `.gitleaksignore` only for values that are public by design or already revoked.
- A secret that was ever pushed must be **revoked**. Removing it from Git is not enough, because copies may exist.

## Personal data

- Phone numbers and addresses are shown only to the people in a booking.
- Workers' public profiles come from a view that leaves out private fields.
- Diagnostics do not read the IMEI, the serial number or the exact location.
- People can ask for their account to be deleted in the app.

## Known limits

- Session details in the app are kept in ordinary app storage, not in an encrypted store.
- Some rate limits are counted per server process.
- There has been no independent security test.

## Checklist for a change

- [ ] The server checks access, not only the interface
- [ ] New tables have row-level security and policies
- [ ] New functions have a fixed `search_path` and limited `EXECUTE`
- [ ] No secret in code, logs, tests or documents
- [ ] Sensitive actions write to the audit log
