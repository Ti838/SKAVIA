# Release Artifacts & Remaining External Setup (`PENDING_OWNER_ACTIONS.md`)

1. **Completed Approved Actions (December 13, 2026):**
   - **Supabase Clean-Slate Purge Executed:** Removed test customer row (`3ZlSWCFuB8aZ3ZJuMhatypV5E9g2`), `customer_profiles` (`2`), `user_notifications` (`2`), `fcm_tokens` (`1`), `email_delivery_logs` (`8`), `admin_login_events` (`16`), `user_sessions` (`11`), `admin_invitations` (`1`), `app_release_events` (`158`), and dev Storage files under `avatars/tmarlT1I0EZ0qtFq53vDGPHst1m1/*` & `user-profiles/tmarlT1I0EZ0qtFq53vDGPHst1m1/*`.
   - **Preserved Production Core:** Primary Super Admin (`tmarlT1I0EZ0qtFq53vDGPHst1m1`), `system_bootstrap_state` (`is_completed: true`), `roles`, `permissions`, `role_permissions`, `branches`, `categories`, `services`, `skills`, `commission_rules`, `tax_configurations`, `chart_of_accounts`, `document_sequences`, `system_settings`, and `audit_logs`.
   - **Unified Signed Release `1.0.16+2016` Published:** Built signed universal APK (`51,095,628` bytes, SHA-256 `e504e3967d4cb453d0151643e8a4fb066ace348fbecc7a27b052de3181b0db20`, signing cert `a6c6ad658e258775d27e56e280f75c61f707aa8c27de62274e3ebd0a6f0c02c1`), deleted obsolete GitHub releases `v1.0.1`–`v1.0.15`, updated GitHub Release `v1.0.16`, published `1.0.16` in `app_releases`, and updated Vercel `NEXT_PUBLIC_ANDROID_VERSION` & `NEXT_PUBLIC_ANDROID_APK_URL`.

2. **Remaining External / Hardware Items Requiring Account Owner Action:**
   - **Firebase Auth Test Users Cleanup:** `firebase-tools` CLI supports export/import only and does not expose a single-user delete subcommand without a Google Service Account private key; remove the 4 non-Primary test accounts (`3ZlSWCFuB8aZ3ZJuMhatypV5E9g2`, `IZkMD8HpImZczVnkwDciQQDVTu52`, `WrXatySNu4Rnd92Iuc86IUm5rPg1`, `puwkHNDqC5ZMTjoKRWHsUbEpeDO2`) directly in Firebase Console -> Authentication -> Users, keeping `tmarlT1I0EZ0qtFq53vDGPHst1m1` (`timonbiswas33@gmail.com`).
   - **Live SSLCommerz Credentials:** Set `SSLCOMMERZ_STORE_ID`, `SSLCOMMERZ_STORE_PASSWD`, and `SSLCOMMERZ_IS_SANDBOX=false` in Vercel when switching from sandbox.
   - **BD SMS OTP Provider:** Configure `SMS_PROVIDER` (`bulksmsbd` / `sslwireless` / `greenweb` / `webhook`) credentials in Vercel for carrier SMS OTP.
   - **Tax BIN Registration:** Update `tax_configurations` once company BIN/VAT registration is verified.
   - **Automated B2C MFS Payouts:** Currently `AUTO_PAYOUT_UNCONFIGURED` (manual settlement reference workflow is live).
   - **Desktop / Apple Native Builds:** Visual Studio C++ Desktop workload required on Windows to build `.exe`; macOS + Xcode + Apple Developer Program required for iOS/iPadOS/macOS builds and TestFlight.
