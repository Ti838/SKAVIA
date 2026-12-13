# Release Artifacts & Clean V1.0.0 Inventory (`PENDING_OWNER_ACTIONS.md`)

1. **GitHub Releases Observed via `gh release list`:** `v1.0.16` (tagged `Latest`, assets `skavia-latest.apk`, `skavia-v1.0.16.apk`), `v1.0.15`, `v1.0.14`, `v1.0.13`, `v1.0.12`, `v1.0.10`, `v1.0.9`, `v1.0.8`, `v1.0.7`, `v1.0.2`.
2. **Supabase `app_releases` Observed (`9` rows):** `1.0.15` is `published`, `1.0.14` down to `1.0.0` are `archived`.
3. **Safety Gate Requiring Explicit Owner Approval Before Deletion/Reset:**
   - Cleaning obsolete GitHub Releases / tags (`v1.0.2`..`v1.0.16`) and replacing with a fresh `v1.0.0` release vs keeping Android Play/OTA `versionCode` monotonic (`2016`+).
   - Purging non-Primary test Firebase Auth users (`4` accounts), test `public.users` (`3ZlSWCFuB8aZ3ZJuMhatypV5E9g2`), `customer_profiles` (`2`), `user_sessions` (`11`), and `avatars/` / `user-profiles/` test objects.
4. **Remaining External Setup:**
   - Live SSLCommerz credentials (`SSLCOMMERZ_IS_SANDBOX=false`).
   - BD SMS OTP gateway (`SMS_PROVIDER` + API keys in Vercel).
   - Verified tax BIN registration (`tax_configurations`).
   - Automated B2C worker payout gateway (`AUTO_PAYOUT_UNCONFIGURED`; manual settlement reference currently active).
   - Visual Studio C++ Desktop workload (for Windows `.exe`) and macOS + Xcode + Apple Developer Program (for iOS/iPadOS/macOS builds).
