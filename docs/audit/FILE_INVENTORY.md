# SKAVIA — File Inventory & Safe Cleanup Audit

## 1. Repository Footprint (Stage A Baseline)

| Directory / Asset | Count / Size | Role |
|---|---|---|
| `D:\SKAVIA\lib` | `385` `.dart` files | Flutter client application source |
| `D:\SKAVIA\test` | `27` `.dart` files | Flutter unit & widget tests (`218` test cases) |
| `D:\SKAVIA\admin-web\src` | `226` `.ts`/`.tsx` files (`37` pages, `53` API routes) | Next.js 15 public website + Admin Console + OTP/release backend |
| `D:\SKAVIA\admin-web\tests` | `19` test files (`16` Vitest suites, `75` tests; Playwright configs) | Automated web unit, integration & E2E suites |
| `D:\SKAVIA\supabase\migrations` | `16` `.sql` files + `seed.sql` | Authoritative PostgreSQL `17.11` schema & reference taxonomy |
| `D:\SKAVIA\supabase\functions` | `3` Edge Functions (`analyze-requirement`, `create-sslcommerz-session`, `verify-sslcommerz-ipn`) | Deno serverless Edge Functions |
| `D:\SKAVIA\docs` | `48` markdown & Mermaid `.mmd` files | Technical & architectural documentation |
| `D:\SKAVIA\build` | ~174 MB (gitignored) | Local Flutter test/build cache |
| `D:\SKAVIA\admin-web\public\downloads` | `4` APK files (~191 MB) + `staged-release.json` | Fallback local/static APK distribution assets (`v1.0.0+1`) |

---

## 2. Verified `SAFE TO REMOVE` Candidates

| Target Path | Size / Lines | Evidence of Non-Use | Action |
|---|---|---|---|
| `D:\SKAVIA\build\` | ~174 MB | Gitignored Flutter build/test cache (`*.dill`, test artifacts); regenerates via `flutter test` / `flutter build`. | Remove directory |
| `D:\SKAVIA\supabase\.temp\` | 9 files | Supabase CLI local state (`cli-latest` + `linked-project.json` accidentally tracked). | `git rm --cached` + add to `.gitignore` |
| `D:\SKAVIA\supabase_schema.sql` | 1,921 B | Comment-only index to obsolete `supabase/schema/01..12`. Only cited by doc comments. | Remove after updating refs |
| `D:\SKAVIA\admin-web\public\sounds\*.wav` | ~229 KB (4 files) | Zero imports/strings across `admin-web/src/` and `tests/` (Flutter uses `assets/sounds/`). | Remove 4 WAV files |
| `D:\SKAVIA\admin-web\public\images\skavia_app_mockup*.png` | ~1.44 MB (3 files) | Zero references across `admin-web/src/` and `tests/` (`SmartphoneDeviceMockup.tsx` uses CSS + emblem). | Remove 3 mockup PNGs |
| `D:\SKAVIA\admin-web\src\components\navigation\LanguageSwitcher.tsx` | 9 lines | Returns `null`; zero imports anywhere. | Remove file |
| `D:\SKAVIA\lib\features\navigation\domain\models\app_role_mode.dart` | 1 line | Unused re-export of `shared/enums/app_role_mode.dart`. | Remove file |
| `42` unused `.dart` files in `D:\SKAVIA\lib` | 42 files | Verified zero imports in `lib/`, `test/`, `AppRouter`, or build scripts (see `REMOVED_FILES.md` in Stage B). | Remove 42 files cleanly |

---

## 3. Verified `KEEP / CONSOLIDATE` Items

| Target Path | Evidence & Reason | Action |
|---|---|---|
| `D:\SKAVIA\supabase\schema\01..13` | Legacy SQL files superseded by `supabase/migrations/`, **referenced by 3 active tests** (`phase8`, `phase9`, `phase5_sync_security_audit_test.dart`). | Migrate 3 tests to `supabase/migrations/` before deleting legacy tree |
| `D:\SKAVIA\docs\backend\storage.md` | Filename is lowercase on Windows NTFS while tests/index reference `STORAGE.md`. | Rename to `STORAGE.md` and consolidate stale `docs/backend/` pairs |
| `D:\SKAVIA\lib\data\tables\database_tables.dart` | 2-line shim imported by 25 files. | Consolidate imports to `core/constants/database_tables.dart` or retain shim until updated |
| `D:\SKAVIA\lib\features\customer\presentation\widgets\avatar_picker_sheet.dart` | 3-line shim imported by 4 files. | Consolidate imports or retain cleanly |
| `D:\SKAVIA\lib\features\admin\` (7 files) | Locked behind `ProtectedAdminRoute` web-only guard; directly imported by 3 Flutter test files (`phase6`, `phase8`, `stage_e`). | Keep read-only/guard behavior intact to preserve test & route-lock guarantees |
| `D:\SKAVIA\admin-web\public\downloads\*.apk` | Referenced by 6 web UI/API files (`DownloadHubScreen.tsx`, `distribution-snapshot.ts`, etc.). | Keep until CDN/Supabase releases pipeline explicitly replaces fallback paths |
