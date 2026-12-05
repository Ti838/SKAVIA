# SKAVIA — Centralized Email Service Architecture (Current vs. Proposed Brevo + Resend Design)

## 1. Current State Observed in `admin-web/src/server/services/email.ts`
- **SMTP (`nodemailer`)**: Attempted first if `SMTP_HOST`, `SMTP_USER`, `SMTP_PASS` are all set.
- **Resend HTTP API (`fetch('https://api.resend.com/emails')`)**: Attempted fallback if `RESEND_API_KEY` is set; retries once with `onboarding@resend.dev` on unverified domain 403.
- **Brevo**: **Not yet integrated** anywhere in `D:\SKAVIA`.
- **Gaps**: No `email_delivery_logs`, no idempotency keys, no email header/template injection sanitization helper, no webhook verification (Resend Svix / Brevo signature), no retry worker (`background_jobs` unused), and only 3 templates exist (`sendAdminInvitationEmail`, `sendNewDeviceSecurityAlert`, `sendUserOtpEmail`).

## 2. Proposed Centralized Service Design (For Phase F–G Approval)
1. **Single Server-Only Layer (`admin-web/src/server/services/email.ts` + Edge helper if needed):**
   - Route transactional traffic cleanly without duplicating sends:
     - **Primary Transactional (`Auth OTP`, `Admin/Staff Invitations`, `Security Alerts`, `Receipts`, `Support Updates`):** Configurable routing priority between **Brevo HTTP v3 API** (`BREVO_API_KEY`), **Resend HTTP API** (`RESEND_API_KEY`), and verified **SMTP** (`SMTP_*`), with idempotency key lookup in `email_delivery_logs` before failover so duplicate sends never occur when Provider A already accepted a message.
2. **Database Tracking & Webhook Security:**
   - Add `public.email_delivery_logs` (`delivery_id`, `idempotency_key UNIQUE`, `provider`, `provider_message_id`, `template_key`, `recipient_email`, `status`, `error_summary`, `created_at`) with RLS `service_role` only.
   - Verify signed provider webhooks (`Svix` headers for Resend; token/HMAC/IP allowlist + `webhook_events` idempotency for Brevo) and never mark `"delivered"` without provider 2xx acceptance / webhook confirmation.
3. **Security Controls:**
   - Reject CR/LF header injection in subject/recipient, HTML-escape all dynamic template variables, prohibit sending plaintext passwords/tokens/raw secrets in email bodies (link-only expiring hashes), validate `EmailSchema`, apply per-recipient/IP rate limiting, and keep all API keys server-only.
