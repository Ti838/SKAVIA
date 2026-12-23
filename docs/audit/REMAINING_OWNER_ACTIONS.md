# SKAVIA — Remaining Owner-Only Actions

All autonomous engineering, Git commit/push, Vercel production deployment, live route smoke tests, Supabase backup, and presence migration (`20261223000002`) are complete. Only actions requiring owner credentials, external consoles, or physical hardware remain:

1. **Live Payment & SMS Credentials:** Configure live `SSLCOMMERZ_STORE_ID` / `SSLCOMMERZ_STORE_PASSWD` (`SSLCOMMERZ_IS_SANDBOX=true`) and `SMS_PROVIDER` carrier credentials.
2. **Store Signing & Identifiers:** Confirm Play Store `applicationId` (`com.example.skavia`), supply Android release keystore secrets, and supply Apple Developer signing secrets + macOS runner for iOS `.ipa`.
3. **Production Data & Auth Hygiene:** Decide whether to retain or purge the `47` users / `12` bookings / `11` payments in `mfsrvtvgjrwrwapkmlxg` and remove the 4 non-primary Firebase test users if no longer needed.
4. **Vercel Region & Analytics:** Authorize switching `functionDefaultRegions` from `iad1` to `sin1`/`bom1` near Supabase APAC and enabling Vercel Web Analytics.
5. **Physical Hardware QA:** Execute [PHYSICAL_DEVICE_TEST_CHECKLIST.md](file:///d:/SKAVIA/docs/audit/PHYSICAL_DEVICE_TEST_CHECKLIST.md) on real Android/iOS devices.
