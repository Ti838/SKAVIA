# SKAVIA — Email & Notification Infrastructure Status (Post-Remediation)

**Implemented Files:** `admin-web/src/server/services/email.ts`, `admin-web/src/server/config/env.ts`, `admin-web/src/app/api/public/webhooks/email/route.ts`, `supabase/migrations/20261205000019_security_hotfixes_receipts_and_ticketing.sql`.

| Capability | Status | Implementation Summary |
|---|---|---|
| **Brevo HTTP v3 (`https://api.brevo.com/v3/smtp/email`)** | **IMPLEMENTED & TESTED** | Supported via `BREVO_API_KEY`, `BREVO_FROM_EMAIL`, `BREVO_FROM_NAME` with configurable `EMAIL_PROVIDER_PRIORITY` failover across Brevo, Resend, and Nodemailer SMTP. |
| **Resend & SMTP Failover** | **IMPLEMENTED & TESTED** | Supported alongside Brevo with single explicit failure propagation (`NotConfigured` / `DeliveryFailed`, zero silent mock sends). |
| **Header Injection & Rate Guard** | **IMPLEMENTED & TESTED** | Rejects `\r\n` control characters in email header fields and limits per-recipient bursts. |
| **Audit Logging & Idempotency** | **IMPLEMENTED (Migration 19)** | Persists delivery attempts in `public.email_delivery_logs` keyed by `idempotency_key` (`admin-invite:*`, `receipt:*`, `credit_note:*`, `ticket-open:*`, `staff-invite:*`). |
| **Signed Webhook Delivery Tracking** | **IMPLEMENTED & TESTED** | `/api/public/webhooks/email` verifies Svix/Resend HMAC-SHA256 signatures and Brevo secret headers before updating `webhook_events` and `email_delivery_logs`. |
| **Operational Templates** | **IMPLEMENTED** | Admin Invite, Staff Invite, Payment Receipt, Refund Credit Note, Support Ticket Update, Recruitment Stage Update, New-Device Security Alert, and OTP emails. |
