# Repository structure

```text
SKAVIA/
├── lib/                    Flutter app
│   ├── app/                Start-up, routes, theme
│   ├── core/               Services used everywhere: network, storage, language, location
│   ├── shared/             Widgets, dialogs and states used by several features
│   ├── features/           One folder per feature
│   └── l10n/               Generated translations
├── test/                   Flutter tests
├── assets/                 Images, sounds and fonts
├── android/ ios/ web/ windows/ linux/ macos/
├── admin-web/              Website and portals (Next.js)
│   ├── src/app/            Routes and API handlers
│   ├── src/features/       Screens, one folder per area
│   ├── src/components/     Shared interface parts
│   ├── src/lib/            Contracts, types and helpers used by browser and server
│   ├── src/server/         Server-only code: sign-in, database, email, releases
│   └── tests/              Unit, integration and browser tests
├── supabase/               Migrations, edge functions, seed data
├── database/               Seed notes, shared types, read-only check scripts
├── docs/                   This documentation
├── scripts/                Checks and helper scripts
└── .github/workflows/      Tests and release builds
```

## Where new code goes

- App code for one feature goes in `lib/features/<feature>/`. Move it to `shared/` or `core/` when a second feature needs it.
- A portal screen has two files: `<Name>Screen.tsx` for layout and `use-<name>.ts` for data and actions.
- Code that uses a secret goes in `admin-web/src/server/`.
- A database change is always a new file in `supabase/migrations/`.

Built apps, signing keys and real environment files are ignored by Git. Release files are published on [GitHub Releases](https://github.com/Ti838/SKAVIA/releases).
