# SKAVIA — Mobile Product Completion Matrix (Flutter)

**Audit Date:** 2026-12-23  
**Scope:** `lib/` (`1.0.1+2`, Flutter 3.47.2, Dart 3.13.2) — Mobile First Gate

## 1. Role Workflows

| Role | Feature / Screen | Implementation Evidence | Verification | Status |
|---|---|---|---|---|
| **Customer** | Auth, Onboarding, Role Selection, OTP | `login_screen.dart`, `register_screen.dart`, `otp_verification_screen.dart`, `role_selection_screen.dart` | `flutter analyze` + `auth_profile_settings_widgets_test.dart` | COMPLETE |
| **Customer** | 8-Branch Discovery, Catalog, AI Intake, Matching, Radar Map | `category_catalog_screen.dart`, `skavia_ai_screen.dart`, `post_requirement_screen.dart`, `candidate_matches_screen.dart`, `branch_model.dart` (`CORP->BIZ`) | `branch_model_test.dart` + `order_lifecycle_and_matching_test.dart` | COMPLETE |
| **Customer** | Booking -> Chat -> Quote Negotiation -> Escrow Checkout -> 4-Digit Arrival OTP -> Review/Dispute | `booking_confirmation_screen.dart`, `chat_room_screen.dart`, `checkout_escrow_screen.dart`, `job_otp_dialog.dart`, `submit_review_screen.dart`, `submit_complaint_screen.dart` | `security_settlement_test.dart` + `booking_timeline_screen.dart` | COMPLETE (Automated) / BLOCKED (Live SSLCommerz Sandbox-only) |
| **Worker** | Profile, Skills, Availability, Portfolio, Verification | `worker_edit_profile_screen.dart`, `availability_calendar_screen.dart`, `portfolio_management_screen.dart`, `nid_verification_screen.dart` | `worker_team_billing_admin_widgets_test.dart` | COMPLETE |
| **Worker** | Incoming Requests, Quote Proposal, Active Job, Arrival OTP, Wallet, Earnings & Payouts | `incoming_requests_screen.dart`, `active_job_screen.dart`, `worker_job_otp_sheet.dart`, `worker_earnings_screen.dart`, `worker_withdrawal_sheet.dart` (`get_worker_wallet_summary`, `request_worker_payout`) | `worker_team_billing_admin_widgets_test.dart` + `security_settlement_test.dart` | COMPLETE (15% / 85% / 0% verified) |
| **Business** | Business Mode (`AppRoleMode.enterprise`), Project Creation, Team Assembly, Bookings, Invoices | `business_dashboard_view.dart`, `create_project_dialog.dart`, `project_dashboard_screen.dart`, `invoice_screen.dart`, `transaction_history_screen.dart` | `worker_team_billing_admin_widgets_test.dart` | COMPLETE |
| **Team Leader** | Team Discovery, Roster, Member Management, Task Assignment, Task Board, Progress Tracking | `team_discovery_screen.dart`, `team_roster_screen.dart`, `assign_task_screen.dart`, `task_board_screen.dart`, `project_dashboard_screen.dart` | `worker_team_billing_admin_widgets_test.dart` | COMPLETE |
| **Admin (Mobile Lock)** | Fail-Closed Web-Only Admin Lock | `ProtectedAdminRoute` (`enforceWebOnlyAdminLock = true`) in `route_guards.dart` | `worker_team_billing_admin_widgets_test.dart` | COMPLETE |

## 2. Shared Infrastructure & 8 Branches

| Area | Evidence | Status |
|---|---|---|
| **8 Branches (`HOME`, `TECH`, `AGRI`, `LOGI`, `DIGI`, `BIZ`, `CONS`, `EVNT`) + `CORP->BIZ`** | `BranchModel.defaultBranches`, `BranchModel.fromJson`, `CatalogRemoteDataSource.getBranches()` | COMPLETE |
| **Firebase Auth -> Supabase JWT Bridge & Session Persistence** | `lib/app/bootstrap.dart` (waits for `authStateChanges().first` & desktop restore before Supabase init + claim bootstrap) | COMPLETE |
| **FCM Push, Local Notifications, Offline Sync, Theme Restoration** | `fcm_push_service.dart`, `notification_service.dart`, `offline_sync_queue_manager.dart`, `app_theme_service.dart` | COMPLETE |
| **Android APK Build & Release Signing** | `android/app/build.gradle.kts` (`minSdk=24`, `targetSdk=36`), `app_update_service.dart` (SHA-256 verified) | COMPLETE (Debug APK built; Signed Release requires GitHub/local keystore secrets; Play Store `com.example.skavia` decision pending) |
| **iOS Build & Physical Hardware QA** | `ios/Runner/Info.plist`, `.github/workflows/release-ios.yml` | PARTIAL (Config complete; signed `.ipa` & physical iOS/Android hardware QA NOT TESTED here) |
