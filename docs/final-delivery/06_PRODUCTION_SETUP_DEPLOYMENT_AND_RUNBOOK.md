# 06 — Production Setup, Deployment & Verification Runbook

- **GitHub Repository:** `https://github.com/Ti838/SKAVIA.git` (`main` branch, CI workflows for Flutter Mobile & Admin Web).
- **Vercel Production:** `prj_0L7zwDASVxNgo7QG68fnOmdcajKP` (`https://skavia-bd.vercel.app`, Root Directory `admin-web`).
- **Supabase Production:** `mfsrvtvgjrwrwapkmlxg` (`ap-northeast-1`, `npx supabase db push --remote`).
- **Standard Verification Commands:**
  ```powershell
  # Web Checks
  Set-Location d:\SKAVIA\admin-web; npm run typecheck; npm run lint; npm test; npm run build
  # Flutter Checks
  Set-Location d:\SKAVIA; dart analyze lib/features/billing lib/core/utils/pdf_invoice_generator.dart
  # Database State Check & Snapshot Backup
  Set-Location d:\SKAVIA; node database/scripts/verify-clean-state.mjs; node database/scripts/export-backup.mjs
  ```
