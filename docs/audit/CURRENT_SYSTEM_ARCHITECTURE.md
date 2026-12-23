# SKAVIA — Current System Architecture (Phase 0)

1. **Identity & Auth Bridge:** Firebase Auth owns client mobile/desktop identity; `sync-firebase-auth` Edge Function mints Supabase-compatible JWT claims; `admin-web` verifies Firebase ID tokens + Supabase `admin_users` + `admin_sessions` + WebAuthn Passkeys + Step-Up MFA (`ADMIN_SESSION_COOKIE` HTTP-only HMAC cookie).
2. **8 Specialization Branches:** `HOME`, `TECH`, `AGRI`, `LOGI`, `DIGI`, `BIZ`, `CONS`, `EVNT` (with `CORP` -> `BIZ` legacy resolution in DB/app).
3. **Financial Invariant:** `15%` SKAVIA platform share, `85%` worker/team pool, `0%` customer surcharge (`commission_rules`, server-side calculation, immutable ledger, maker-checker payout/refund approvals).
4. **Booking Lifecycle:** `Post Requirement` -> `AI Skill Analysis & Matching` -> `Booking Request` -> `Chat & Quote Negotiation` (`booking_quotes`) -> `Mutual Agreement` -> `SSLCommerz Escrow Payment` -> `4-digit Arrival OTP` -> `Completion & Settlement`.
