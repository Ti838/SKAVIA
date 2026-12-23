# SKAVIA — Remaining Owner-Only Actions (Zero-Budget Policy)

All autonomous engineering, Git commit/push, Vercel production deployment (`https://skavia-bd.vercel.app`), live route smoke tests, Supabase backup (`C:\Users\Hp\skavia-backups\pre-presence-20261223\manifest.json`), and presence migration (`20261223000002`) are complete using existing free-tier accounts and local tooling.

Under the **STRICT ZERO-BUDGET DEVELOPMENT POLICY**, paid purchases and subscription upgrades are intentionally deferred. Only zero-cost owner decisions and physical-device checks remain:

1. **Free-Tier Hosting & Usage Monitoring (No Paid Upgrades):** Keep existing Vercel (`skavia-bd.vercel.app`, `iad1`), Supabase (`mfsrvtvgjrwrwapkmlxg`), Firebase, and GitHub free tiers as-is; do not switch regions or enable paid analytics/upgrades.
2. **Production Data & Auth Hygiene (Owner Decision):** Decide whether to retain or purge existing records (`47` users / `12` bookings / `11` payments in `mfsrvtvgjrwrwapkmlxg`) and any non-primary Firebase test users.
3. **Physical Hardware QA (Zero Cost):** Execute [PHYSICAL_DEVICE_TEST_CHECKLIST.md](file:///d:/SKAVIA/docs/audit/PHYSICAL_DEVICE_TEST_CHECKLIST.md) by sideloading the free local Android debug APK (`build\app\outputs\flutter-apk\app-debug.apk`) onto a real Android phone/tablet.
4. **Deferred Paid Dependencies (Do Not Purchase Unless Commercial Launch Is Approved):**
   - Live SSLCommerz / bKash / Nagad merchant accounts (currently running in sandbox/mock mode with `SSLCOMMERZ_IS_SANDBOX=true`).
   - Paid Bangladesh SMS gateway credits (currently using free Email OTP fallback and dev/mock SMS path).
   - Google Play Console registration and Apple Developer membership / macOS signing runner for iOS `.ipa`.

See [ZERO_BUDGET_FEATURE_CLASSIFICATION.md](file:///d:/SKAVIA/docs/audit/ZERO_BUDGET_FEATURE_CLASSIFICATION.md) for the full 4-category breakdown.