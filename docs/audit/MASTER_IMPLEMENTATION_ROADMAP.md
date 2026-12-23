# SKAVIA — Master Implementation Roadmap (Phase 0 -> Phase 6)

| Phase | Task | Target Files | Priority |
|---|---|---|---|
| **Phase 1-2** | Create unified dynamic & dedicated branch landing infrastructure for all 8 SKAVIA branches (`HOME`, `TECH`, `AGRI`, `LOGI`, `DIGI`, `BIZ`, `CONS`, `EVNT`, + `CORP`->`BIZ` redirect) | `admin-web/src/app/(public)/branches/[code]/page.tsx`, `BranchDetailScreen.tsx`, `public-site-data.ts` | P0 |
| **Phase 2** | Implement missing public website pages: `/pricing`, `/refund-policy`, `/community-guidelines`, plus clean routes/aliases `/trust-safety`, `/become-a-worker`, `/help` | `admin-web/src/app/(public)/*`, `admin-web/src/features/public-website/screens/*` | P0 |
| **Phase 3-4** | Wire `PublicHeader.tsx`, `PublicFooter.tsx`, `HeroSection`, `BranchesOverviewScreen.tsx`, and `sitemap.ts` to all 8 branches & new pages; add `prefers-reduced-motion` & offscreen pause to `CinematicAtmosphereCanvas.tsx` | `PublicHeader.tsx`, `PublicFooter.tsx`, `PublicWorkflowSections.tsx`, `BranchesOverviewScreen.tsx`, `sitemap.ts`, `CinematicAtmosphereCanvas.tsx` | P1 |
| **Phase 4** | Enable Vercel Web Analytics / optimize `next.config.ts` & check `admin-web` production build | `admin-web/next.config.ts`, Vercel MCP | P1 |
| **Phase 5** | Add/update Vitest unit tests for all 8 branches, new public routes, sitemap, and `CORP`->`BIZ` resolution; run `tsc`, `eslint`, `vitest`, `next build`, and `flutter analyze` / `flutter test` | `admin-web/tests/unit/*` | P0 |
| **Phase 6** | Verify deployment readiness & report external owner gates | `docs/audit/*` | P0 |
