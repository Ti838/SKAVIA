# SKAVIA — Production Smoke Test Report (Live `https://skavia-bd.vercel.app`)

**Verified Against Deployment:** `dpl_BjJwFGrt2UfaXDggv2Utoy3ewKvw` (`8019d783de3dbc235a6fc9b7a53141d470bb1845`)

| Route | HTTP Status | Observed Behavior |
|---|---|---|
| `/` | `200` | Home page rendered (`total=1.29s`) |
| `/pricing` | `200` | 85/15/0 pricing page live (`total=0.90s`) |
| `/branches/home`, `technical`, `agri`, `logi`, `digi`, `biz`, `cons`, `evnt` | `200` | All 8 branch landing pages live (`0.70s–0.93s`) |
| `/branches/corp` | `308` | Permanent redirect to `/branches/biz` |
| `/refund-policy`, `/community-guidelines`, `/cookie-policy` | `200` | Legal policy routes live (`0.64s–0.86s`) |
| `/services-catalog?branch=AGRI` | `200` | Filtered catalog route live (`0.70s`) |
| `/sitemap.xml`, `/robots.txt` | `200` | SEO crawl routes live (`0.62s–0.65s`) |
| `/api/health` | `200` | DB health endpoint live (`1.30s`) |
| `/dashboard` (unauth), `/super-admin` (unauth) | `307` | Redirects fail-closed to `/login` |
| `/api/admin/dashboard` (unauth) | `401` | Fails closed with Unauthorized |
| `get_runtime_errors` (1h) | `0` errors | Clean production runtime |
