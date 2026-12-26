# Local setup

## You need

- Flutter 3.47.2 (stable) and Java 17 for Android builds
- Node.js 22
- Git

Access to the Supabase, Firebase and Vercel projects is given by the project owner.

## App

```powershell
flutter pub get
flutter run
```

The app has public default values for the production project, so `flutter run` talks to the live backend. To use another project, pass the values listed in [environment variables](environment-variables.md):

```powershell
flutter run --dart-define=SUPABASE_URL=https://your-project.supabase.co --dart-define=SUPABASE_ANON_KEY=your-key
```

## Website and portals

```powershell
cd admin-web
npm ci
Copy-Item .env.example .env.local
npm run dev
```

Fill in `.env.local` first. The site runs at http://localhost:3001. On Windows, `scripts\start-admin-web.cmd` starts the same server.

## Check your setup

```powershell
flutter analyze --no-pub lib test
flutter test --no-pub
cd admin-web
npm run typecheck
npm run lint
npm test
```
