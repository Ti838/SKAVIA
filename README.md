<p align="center">
  <img src="assets/images/skavia_logo.png" alt="SKAVIA" width="220"/>
</p>

<h1 align="center">SKAVIA</h1>
<p align="center">Every Skill. Every Opportunity.</p>

SKAVIA connects customers in Bangladesh with skilled workers. Customers book and pay for services, workers run their jobs and earnings, and businesses manage projects with teams. Admins and staff work in web portals.

- **Website:** https://skavia-bd.vercel.app
- **Downloads:** [GitHub Releases](https://github.com/Ti838/SKAVIA/releases)
- **Documentation:** [docs/README.md](docs/README.md)

## What is in this repository

| Folder | Contents |
| --- | --- |
| `lib/`, `test/` | Flutter app for Android, Windows and Linux. iOS and macOS build but are not released |
| `admin-web/` | Public website and the admin and staff portals, built with Next.js 15 |
| `supabase/` | PostgreSQL migrations and edge functions |
| `database/` | Read-only checks, seed notes and shared types |
| `docs/` | Documentation |

## How it works

1. A customer books a worker or posts a requirement.
2. The worker accepts or sends a price. The customer pays online or in cash.
3. The customer checks the finished work and shares a 4-digit code. The code completes the job and releases the payment.

SKAVIA keeps 15% of the price and the worker receives 85%. Customers pay no extra fee.

## Run it

You need Flutter 3.47.2 and Node.js 22. The [local setup guide](docs/getting-started/local-setup.md) explains the environment file.

```powershell
flutter pub get
flutter run
```

```powershell
cd admin-web
npm ci
npm run dev
```

## Test it

```powershell
flutter analyze --no-pub lib test
flutter test --no-pub
cd admin-web
npm run typecheck
npm run lint
npm test
npm run build
```

## More

[Architecture](docs/architecture/system-architecture.md) · [Database](docs/database/schema.md) · [Roles and permissions](docs/authorization/roles-and-permissions.md) · [Android release](docs/build-and-release/android-release.md) · [Deployment](docs/deployment/admin-web.md) · [Changelog](CHANGELOG.md) · [Contributing](CONTRIBUTING.md) · [Security](SECURITY.md)

## Ownership

Maintained by Timon Biswas ([@Ti838](https://github.com/Ti838)) and Golam Rakib ([@Rakib-96](https://github.com/Rakib-96)), a product of BITA STUDIO. The source is public to read and is **not** open source. See [LICENSE](LICENSE) and [COPYRIGHT.md](COPYRIGHT.md).
