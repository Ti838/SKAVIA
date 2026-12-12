# SKAVIA Centralized Email Service

## Implemented service

`admin-web/src/server/services/email.ts` is the server-only transactional email
entry point. It supports SMTP (Nodemailer), Brevo's SMTP API, and Resend. The
default configured provider order is `smtp,brevo,resend`; the server-side
`EMAIL_PROVIDER_PRIORITY` setting can change that order. A failed provider
attempt falls through to the next configured provider.

The service checks an existing idempotency key against
`public.email_delivery_logs` before sending, applies a per-recipient hourly
rate limit in the current process, validates recipient addresses, rejects
CR/LF in recipient and subject headers, and records provider attempts. Its
built-in templates HTML-escape dynamic values. Database logging is best effort
and does not block delivery if unavailable.

The delivery log table is created by the migration
`20261205000019_security_hotfixes_receipts_and_ticketing.sql`; RLS is enabled.
Provider acceptance is recorded as `Sent`, not proof that the message reached
the recipient's inbox.

## Provider webhooks

`/api/public/webhooks/email` verifies Resend Svix signatures (including the
timestamp window) and Brevo HMAC or configured shared-secret signatures before
processing events. Events are upserted into `public.webhook_events`, and
recognized delivery, bounce, and failure events update the matching
`email_delivery_logs` record by provider message ID. SMTP does not use this
webhook path.

## Operational limits and validation

- The in-memory rate limit is process-local; it is not a distributed quota.
- Delivery-log writes are deliberately non-blocking, so operators must check
  provider status as well as local records when investigating delivery.
- Provider credentials are configured outside source control. A successful
  configuration check or HTTP acceptance is not a substitute for an approved,
  end-to-end recipient delivery test.
- No live production email test has been sent as part of this audit. Get an
  approved recipient before initiating one.
