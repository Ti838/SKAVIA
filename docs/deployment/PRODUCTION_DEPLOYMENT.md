# Production Deployment and Launch Control

**Current status:** Production deployment is not verified from this checkout.

Use the evidence register and checklist. A successful local development run does not prove that the live service runs this revision.

## Current repository evidence

- The repository contains the Next.js portal, Flutter app, Supabase config, 25 local migrations and Edge Function source.
- The only checked-in release workflow builds a signed Android APK and publishes a GitHub Release on manual dispatch or a matching version tag.
- No checked-in workflow deploys the web portal, applies Supabase migrations, deploys Edge Functions, publishes to Play or releases iOS.
- A Vercel Git integration, if configured outside the repository, is unknown.
- Production provider credentials, remote schema state, backups, merchant activation, store submission and independent assessment were not inspected.
- The current workspace has uncommitted changes; no specific commit SHA is approved for release.

## Before a production change

1. Name the target environment and accountable release owner.
2. Select and review an exact source commit.
3. Confirm provider-side secrets by variable name and access policy; never place values in source or docs.
4. Back up production data and record the recovery point before schema changes.
5. Review migrations, RLS, payment idempotency and rollback/forward-fix plan.
6. Deploy through the intended provider, verify health and critical journeys, and retain deployment IDs/logs.
7. Monitor and record rollback criteria.

## Web, backend and mobile

- **Web:** verify production host/domain, build, environment variables, health checks and rollback. Repository evidence does not establish web auto-deployment.
- **Supabase:** compare local/remote migration history, review pending changes, back up and apply through an approved process; verify policies, functions, storage and logs.
- **Android:** use the documented GitHub Actions workflow for signed APK creation. Play Console submission is separate.
- **iOS:** use the Apple signing/archive/TestFlight/App Store process. No iOS release automation is checked in.

Do not call SKAVIA production-ready until the gates in [Production launch readiness](../reports/SKAVIA_FINAL_RELEASE_READINESS_REPORT.md) are closed and recorded in the [Production evidence register](../reports/SKAVIA_FINAL_RELEASE_READINESS_REPORT.md).
