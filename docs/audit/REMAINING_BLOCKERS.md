# SKAVIA — Remaining Blockers & Owner Action Items

Supabase migrations `01..20` (`mfsrvtvgjrwrwapkmlxg`), Flutter release split APK builds, and `admin-web` production builds are completed cleanly. Only the items below remain **GATED ON OWNER PUSH / DEPLOY OR EXTERNAL CREDENTIALS**:

| ID | Blocker / Pending Action | Category | Required Actor / Condition | Impact if Unresolved |
|---|---|---|---|---|
| **BLK-01** | **`git push` & Vercel Web Deployment (`https://skavia-bd.vercel.app`)** | Production Deployment | Explicit owner approval (`git push` / Vercel deploy) | All fixes and new portals (`/hr`, `/staff`, `/support`, `/team-leader`, `/super-admin`, PDF receipts, email transport) are committed locally and live on Supabase (`01..20`), awaiting GitHub push + Vercel deploy. |
| **BLK-02** | **Configure Live Email & Push Secrets (`BREVO_API_KEY`, `RESEND_API_KEY`, `WEBHOOK_SECRET`, `FIREBASE_SERVICE_ACCOUNT_JSON`)** | External Credentials | Set in Vercel + Supabase Edge Function Secrets | Email transport & webhook signature handlers explicitly enforce real delivery/failure tracking without fabricating sent status when unconfigured; FCM push requires `FIREBASE_SERVICE_ACCOUNT_JSON`. |
| **BLK-03** | **Live SSLCommerz Gateway & Automated MFS Payout APIs** | External Credentials | Merchant store ID/passwd + bKash/Nagad payout agreements | Checkout/refund gateway logic works against SSLCommerz API once live credentials are bound; payouts use Maker-Checker manual settlement tracking. |
| **BLK-04** | **GitHub `main` Branch Protection & Secret Rotation (`@Ti838`)** | GitHub Governance | Repository owner `@Ti838` | `main` branch protection and `.gitleaksignore` token rotation remain owner-managed repository governance tasks. |
