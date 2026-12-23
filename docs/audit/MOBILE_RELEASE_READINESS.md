# SKAVIA — Mobile Release Readiness
- **Ready Locally:** Dart/Flutter code, 4-role workflows, 8-branch taxonomy, single-flight session refresh, presence system, light/dark/system theme persistence, and 258 automated unit/widget tests.
- **External / Hardware Blockers:**
  1. Apply `supabase/migrations/20261223000002_user_presence_and_privacy.sql` to remote Supabase when authorized.
  2. Live SSLCommerz (`SSLCOMMERZ_IS_SANDBOX=true`) & BD SMS carrier (`SMS_PROVIDER`) credentials.
  3. Android Play Store package ID decision (`com.example.skavia`) & local/CI release keystore signing.
  4. Apple Developer signing secrets + macOS runner for iOS `.ipa`, and physical Android/iOS hardware QA.
