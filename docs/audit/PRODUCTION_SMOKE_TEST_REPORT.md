# SKAVIA — Production Smoke Test Report
- Existing production `/`: HTTP 200 (`316–360 ms` warm); `/api/health`: HTTP 200 (`database: ok`); `get_runtime_errors` (7d): `0` errors.
- New local routes (`/branches/agri..evnt`, `/pricing`, `/refund-policy`, `/community-guidelines`, `/cookie-policy`) verified locally via `next build` & Playwright E2E (`22/22` passed); post-deploy smoke test pending deployment authorization.
