# Project Status & Quality Metrics

## 1. Current Development Phase

- **Product:** SKAVIA
- **Current Version:** `1.0.1+2` (Hardened Release Candidate — Conditionally Ready Pending Owner/Credential Sign-Offs)
- **Maintainers:** Timon Biswas ([@Ti838](https://github.com/Ti838)), Golam Rakib ([@Rakib-96](https://github.com/Rakib-96)), `bita-studio`
- **Status:** Stage B–L cleanup, database hardening (Migration 17), Edge Functions (4 deployed), Flutter/Admin-Web integration fixes, branding/domain cleanup, 20 Mermaid diagrams, and automated checks verified.

---

## 2. Verified Final Test & Build Metrics

| Component | Test Harness | Scope / Count | Status |
| :--- | :--- | :--- | :--- |
| **Flutter Mobile App** | `flutter test --no-pub` | **222 Tests** | Passed (0 failed) |
| **Flutter Analyzer** | `flutter analyze --no-pub lib test` | Whole codebase (`lib` + `test`) | Clean (0 issues) |
| **Admin Web Console** | `vitest run` | **79 Tests (17 files)** | Passed (0 failed) |
| **Admin Web TypeScript** | `tsc --noEmit` | Whole `admin-web` codebase | Clean (0 errors) |
| **Admin Web Linter** | `eslint . --max-warnings=0` | Whole `admin-web` codebase | Clean (0 warnings) |
| **Admin Web Build** | `next build` | Production bundle (66 generated pages + API routes) | Clean (exit 0) |
| **Live Supabase Schema** | `npx supabase migration list --remote` | Migrations `01..17` synced | Verified (`mfsrvtvgjrwrwapkmlxg`, 0 ERROR advisors) |
| **Supabase Edge Functions** | `npx supabase functions deploy` | 4 Active Functions | Deployed (`analyze-requirement`, `create-sslcommerz-session`, `verify-sslcommerz-ipn`, `send-push-notification`) |

---

## 3. Authoritative References
- **Migrations:** `supabase/migrations/20261204000001_...sql` through `20261204000017_production_completeness_and_security_hardening.sql`
- **Database CLI Reset Guard:** [`reset_test_data.sql`](../../supabase/scripts/reset_test_data.sql)
- **Verification Playbook:** [`E2E_VERIFICATION_PLAYBOOK.md`](../testing/E2E_VERIFICATION_PLAYBOOK.md)

## 4. Current Local Workspace Note

- The current checkout contains 25 sequential migration files, including workspace assignments (`22`), review integrity (`23`), proportional refund recovery (`24`), and versioned legal policy/consent evidence (`25`).
- Migrations 22–25 have not been applied to a database in this task. Remote migration status and production behavior require staging verification.
- Test/build metrics above are historical records; they are not results from the current workspace change.

## 5. Current Workspace Validation

- Admin web typecheck, targeted lint, 96-test Vitest suite, and production build passed during this task.
- `dart analyze --no-pub lib test` passed with no issues. The Flutter test suite passed all 230 tests.
- A local Android debug APK build passed at `build/app/outputs/flutter-apk/app-debug.apk`. Gradle, Android Gradle Plugin, and Kotlin emitted upcoming-compatibility warnings; no release signing or deployment was done.
- Production email delivery, SSLCommerz behavior, remote migration state, and live Flutter synchronization have not been verified.
- Proportional 15/85 partial and full refunds are implemented in source. Migration 24 requires finance reconciliation first when historical refund or payout data cannot be safely linked; gateway and database runtime behavior remain unverified.
