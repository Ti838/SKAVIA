# SKAVIA External Integrations Matrix

| Integration | Code Status | Live Verification / Secrets Status |
| :--- | :--- | :--- |
| **Supabase PostgreSQL 17 & PostgREST** | Wired across Flutter & `admin-web` | Local source now contains 25 migrations, including the versioned legal policy and consent-event foundation; live sync was not verified. Apply and verify new migrations on staging before production. |
| **Supabase Storage (`app-releases`, `user-profiles`, etc.)** | Wired & metadata-tracked | Live Verified (`app-releases` APKs & Super Admin profile assets intact) |
| **Supabase Edge Functions (4 functions)** | Deployed & code-synced | Deployed (`analyze-requirement`, `create-sslcommerz-session`, `verify-sslcommerz-ipn`, `send-push-notification`) |
| **Firebase Auth (`skavia-113a3`)** | Wired in Flutter + JWKS verified in Web/Edge | Live project active (`1` Primary Super Admin UID active) |
| **Firebase Cloud Messaging (FCM v1)** | Flutter `FcmPushService` + `send-push-notification` EF | Requires `FIREBASE_SERVICE_ACCOUNT_JSON` Supabase secret for live delivery |
| **SSLCommerz v4 Checkout & Refund API** | Edge Functions + `CheckoutEscrowScreen` + idempotent refund and status-query flow | Requires merchant credentials, registered public IP, and sandbox refund/query confirmation through final `refunded` status |
| **OpenRouter / Groq Requirement AI** | `analyze-requirement` + deterministic SRS fallback | Deterministic fallback verified; live LLM requires external provider API keys in Supabase secrets |
| **Mailjet SMTP / Resend / BD SMS** | Email/SMS OTP routes implemented in `admin-web` | Requires live SMTP / Resend / SMS provider credentials in deployment env |
| **Manual Worker Payout Settlement** | Maker-Checker + settlement recording implemented | `AUTO_PAYOUT_UNCONFIGURED` (disbursements executed manually outside app & logged in Admin Web) |
