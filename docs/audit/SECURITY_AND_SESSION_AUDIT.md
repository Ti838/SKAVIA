# SKAVIA — Security & Session Audit (Phase 0)
- **Web Security Headers (`admin-web/next.config.ts`):** `X-Frame-Options: DENY`, `X-Content-Type-Options: nosniff`, `HSTS`, `Referrer-Policy`, `Permissions-Policy`, `CSP`.
- **Admin Session:** HTTP-only signed cookie (`ADMIN_SESSION_COOKIE`), WebAuthn Passkeys (`@simplewebauthn/server`), Step-Up MFA, 4-surface hostname isolation.
- **Flutter Session (`lib/app/bootstrap.dart`):** Waits for `FirebaseAuth.instance.authStateChanges().first` (8s timeout) and `restoreDesktopSessionIfAvailable()` before Supabase init & `ensureSessionClaimsReady()`, preventing cold-start logout/RLS race conditions.
