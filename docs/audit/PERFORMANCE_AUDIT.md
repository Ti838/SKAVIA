# SKAVIA — Performance Audit (Phase 0)
- **Web:** `PublicHomePage` uses `export const revalidate = 30` + `Promise.all([getPublicDistributionSnapshot, getPublicLiveSnapshot])` with `unstable_cache`. `next.config.ts` enables `avif`/`webp` and `optimizePackageImports: ['lucide-react']`.
- **Vercel Config (`prj_0L7zwDASVxNgo7QG68fnOmdcajKP`):** `fluid: true`, `functionDefaultRegions: ["iad1"]` (US East — suboptimal for Bangladesh/APAC traffic), `webAnalytics.enabledAt: null`, no `@vercel/otel` instrumentation.
- **Client Canvas:** `CinematicAtmosphereCanvas` on home hero should respect `prefers-reduced-motion` and pause offscreen to protect INP/battery.
