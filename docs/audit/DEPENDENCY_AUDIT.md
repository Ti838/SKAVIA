# SKAVIA — Dependency Audit (`pubspec.yaml` & `admin-web/package.json`)

> **Methodology:** Every declared package in `D:\SKAVIA\pubspec.yaml` and `D:\SKAVIA\admin-web\package.json` was traced across `lib/`, `test/`, `admin-web/src/`, `admin-web/tests/`, and build tooling configs. Note: remote registry version checks (`dart pub outdated` / `npm outdated`) are offline-blocked in the sandboxed check environment.

---

## 1. Flutter Dependencies (`D:\SKAVIA\pubspec.yaml`)

- **Total Third-Party Runtime Dependencies:** `19` (`cupertino_icons`, `google_fonts`, `flutter_svg`, `firebase_core`, `firebase_auth`, `google_sign_in`, `firebase_storage`, `supabase_flutter`, `shared_preferences`, `http`, `image_picker`, `flutter_image_compress`, `path_provider`, `webview_flutter`, `url_launcher`, `crypto`, `intl`, `flutter_local_notifications`, `timezone`, `permission_handler`, `device_info_plus`, `package_info_plus`, `open_filex`, `share_plus`, `audioplayers`, `app_links` — all actively imported in reachable runtime code).
- **Dev Dependencies:** `flutter_test`, `flutter_lints`.
- **Unused Dependencies Found:** **0**.
- **Missing Dependency for Complete Implementation:**
  - **`firebase_messaging`** is NOT declared in `pubspec.yaml`, which leaves the PostgreSQL `public.fcm_tokens` table unused with zero push registration (`Stage F` target addition).
- **Exact Pinned Version Observations:**
  - `flutter_local_notifications: 18.0.1` and `permission_handler: 11.3.1` are exact-pinned without `^` (intentional compatibility pins).

---

## 2. Admin Web Dependencies (`D:\SKAVIA\admin-web\package.json`)

- **Runtime Dependencies (`12`):** `next`, `react`, `react-dom`, `@supabase/supabase-js`, `@simplewebauthn/browser`, `@simplewebauthn/server`, `jose`, `lucide-react`, `nodemailer`, `recharts`, `server-only`, `zod` — **100% actively imported**.
- **Dev Dependencies (`13`):** TypeScript (`typescript`, `@types/*`), ESLint (`eslint`, `eslint-config-next`, `@eslint/eslintrc`), Tailwind v4 (`tailwindcss`, `@tailwindcss/postcss`), Vitest (`vitest`, `@vitest/coverage-v8`), Playwright (`@playwright/test`).
- **Unused Dependencies Found:** **0**.
- **Recommendation:** Retain all current dependencies in `admin-web/package.json`; add `firebase_messaging` in `pubspec.yaml` once live FCM token registration & push dispatch are approved.
