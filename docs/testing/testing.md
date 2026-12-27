# Testing

## App

```powershell
flutter analyze --no-pub lib test
flutter test --no-pub
```

Tests are in `test/`. Screen tests check small phones, large text, both languages and both themes.

## Website and portals

```powershell
cd admin-web
npm run typecheck
npm run lint
npm test
npm run build
npx playwright install chromium
npm run test:e2e
```

| Folder | Checks |
| --- | --- |
| `tests/unit` | Rules, contracts, migrations, documentation links, pages rendered on the server |
| `tests/integration` | API routes with an in-memory database: sign-in, permissions, releases, money |
| `tests/e2e` | A production build in desktop and mobile Chrome |

Lint allows no warnings. `test:e2e` needs `npm run build` first.

## Other checks

| Command | Checks |
| --- | --- |
| `node scripts/check-release-consistency.mjs` | Version, changelog, Android settings, workflows |
| `node scripts/check-live-joins.cjs` | Every query of the app and portal is accepted by the live API. Reads no rows |
| `node scripts/check-query-columns.cjs` | Columns used by the app exist in the migrations |

## What automated tests do not prove

Test these by hand on a real phone before a wide release: install and update, push notifications and sounds, Google sign-in, map and location, a sandbox payment, email and SMS delivery. Use the [manual acceptance test](manual-acceptance-test.md).
