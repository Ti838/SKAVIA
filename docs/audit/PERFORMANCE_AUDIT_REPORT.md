# SKAVIA — Performance Audit Report
- `next build` Shared First Load JS: `103 kB`; ISR `revalidate = 30` on public pages.
- Measured `curl.exe` latency: Supabase APAC REST `85–101 ms` warm vs Vercel `iad1` `/api/health` `1142–1283 ms` warm (`~1.05s` cross-region penalty). Recommend `sin1` or `bom1` + Vercel Web Analytics.
