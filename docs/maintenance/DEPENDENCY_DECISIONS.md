# SKAVIA — Dependency Decisions Log

## 1. Stage B Decisions
- **Retained All `pubspec.yaml` Packages (`19` runtime, `2` dev):** All dependencies have verified active imports across `lib/` and `test/`. Exact pins on `flutter_local_notifications: 18.0.1` and `permission_handler: 11.3.1` were preserved intentionally for plugin compatibility.
- **Retained All `admin-web/package.json` Packages (`12` runtime, `13` dev):** Zero unused npm dependencies were found.
- **Retained `lib/features/admin/` Guards & Test Coverage:** Kept `ProtectedAdminRoute` web-only admin lock and read-only `AdminRemoteDataSource` guards rather than stripping the folder, preserving security boundary tests across `phase6_e2e_integration_test.dart`, `phase8_security_and_integrity_test.dart`, and `stage_e_worker_team_billing_test.dart`.
- **Retained `admin-web/public/downloads/*.apk`:** Kept static download fallback binaries intact alongside `app-releases` private bucket distribution until CDN migration is explicitly approved.
- **Queued Addition (`firebase_messaging`):** Identified `firebase_messaging` for Stage F to activate `public.fcm_tokens` push registration cleanly.
