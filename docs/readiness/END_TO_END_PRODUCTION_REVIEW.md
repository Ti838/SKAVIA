# SKAVIA End-to-End Production Review

**Review date:** 12 December 2026

**Environment:** Production Vercel project and linked Supabase project `mfsrvtvgjrwrwapkmlxg`

**Decision:** Hold the schema hardening rollout until Android `1.0.14+2014` is published as a mandatory release in Super Admin and the public distribution API confirms it. The signed GitHub release and Vercel deployment are complete; registry publication and live-device verification are still pending. This review does not certify launch readiness.

## Scope and evidence

This review covers the checked-out web, Flutter, database migration, public release, and deployment configuration. It uses public API responses and provider metadata; no customer records, secret values, or payment credentials were read. No production rows were deleted or changed during the review.

| Area | Verified evidence | Status |
|---|---|---|
| Web source and deployment | ESLint, TypeScript typecheck, and optimized Next.js build pass. Build prerenders 92 pages; six high-traffic public pages use 30-second ISR. Vercel reports success for commit `e6174ec`. | Code is deployed; live route timings still need measurement. |
| Web speed | Public release snapshots cache for 30 seconds. Publish, suspend, rollback, and archive actions invalidate that cache. | Cache and ISR changes are deployed; no production timing benchmark was captured. |
| Mobile source and release | Targeted Dart analyzer, GitHub Flutter analyze, and Flutter tests pass. GitHub built and published signed Android `1.0.14+2014` (48.62 MB), SHA-256 `dda6cc30f4e3ae993b2905899aad7b2502e4c6a4799a6efde5fb5ad207fde1f9`. | [GitHub release](https://github.com/Ti838/SKAVIA/releases/tag/v1.0.14) is available; Super Admin stable publication is pending. |
| Current Android distribution | Before this build, the public update/distribution API reported Android `1.0.13+2013`; iOS is unpublished. | Recheck the public API after publishing `1.0.14+2014` in Super Admin. |
| Supabase schema | Linked migration history is applied through `20261212000004`. Dry-run lists only `20261212000005_security_advisor_hardening.sql` as pending. | Migration has not been applied. The dry-run checks order only; it is not a PostgreSQL execution test. |
| Supabase functions | The earlier production check saw the auth sync, payment, AI, and push functions deployed. | Provider versions must be rechecked after rollout. |
| Payments | SSLCommerz sandbox store-creation email was supplied. Secret names are configured, but secret values/mode were not read and no transaction was run. | Sandbox/live merchant setup and callback verification remain unproven. |
| Sign-in persistence | Source waits for Firebase's restored auth state before routing. | Must be verified by force-closing and reopening the published app on a real phone. |
| Maps/feed | The current Android source uses OpenFreeMap vector styles and a keyless, attributed OpenStreetMap raster fallback. Earlier screenshots show the CARTO “API KEY REQUIRED” tiles from an older installed build. | The new source removes that CARTO dependency, but map tiles, feed behavior, and real specialist availability still need physical-device verification. |
| Certifications | No third-party certificate or audit evidence was supplied. | Do not claim ISO, PCI DSS, SOC 2, or other certification. |
| Monitoring | No UptimeRobot or equivalent probe was verified. | Availability alerting remains a manual operational setup. |

## Changes prepared

- Public home, about, branch, download, and service-catalog routes use 30-second ISR; public release metadata uses a shared 30-second cache.
- Release mutations invalidate the public release cache so a published or rolled-back release becomes visible without waiting for expiry.
- Mobile private profile reads now use `get_my_private_profile()`; booking phone access is scoped to accepted/in-progress requests and the counterpart's sharing preference.
- Migration `20261212000005` narrows client reads on `public.users`, introduces the private profile/contact RPCs, tightens membership helper RPCs, and hardens the advisor findings. It is a schema/permission change, not a data cleanup.
- The Android version is `1.0.14+2014`. The `v1.0.14` GitHub Actions run completed successfully and published the signed APK; Super Admin stable publication remains required.

## Rollout map

```mermaid
flowchart LR
  Web[Customer and admin web] --> Vercel[Vercel pages and API]
  App[Android app] --> Vercel
  Vercel --> Supabase[Supabase Auth, Postgres, Edge Functions]
  Supabase --> Pay[SSLCommerz]
  Source[GitHub source tag] --> Actions[Signed Android build]
  Actions --> Registry[Super Admin release registry]
  Registry --> Update[Website download and app update API]
  Update --> App
```

## Required order

1. **Complete:** Push the reviewed source and confirm Vercel deploys commit `e6174ec`.
2. **Complete:** Create the `v1.0.14` tag; GitHub Actions passed Flutter analyze/tests, built the signed APK, computed its checksum, and published the GitHub release.
3. **Pending Super Admin:** Inspect package ID, version/build, signing certificate fingerprint, mandatory-update setting, and APK checksum; publish `1.0.14+2014` to stable.
4. **Pending:** Confirm the public distribution and update APIs return the published build. Existing users must receive the mandatory update before the client-column grants change.
5. **Pending:** Apply migration `20261212000005` without reset/seed/cleanup flags; recheck migration history, grants, RLS, and the security advisor.
6. On a physical Android device, verify sign-in survives force-close/reopen, profile/NID view, booking contact consent, chat, feed, map tiles, and mandatory update flow.
7. Verify SSLCommerz sandbox checkout, IPN validation, duplicate callback behavior, and refund reconciliation with documented test transactions before enabling live merchant keys.

## Remaining launch gates

- Super Admin publication, API metadata match, and actual install/upgrade verification. The GitHub signed APK build itself has passed.
- Production migration execution and post-migration checks; no production data cleanup is authorized by this report.
- Real device testing for authentication persistence, feed, map, profile, contact-sharing, and update flows.
- SSLCommerz transaction, callback, refund, and reconciliation verification; confirm whether credentials are sandbox or live without exposing their values.
- Uptime monitoring and alert routing.
- Legal review and evidence for any certification claim. An app can follow security controls without being certified.
