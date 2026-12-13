import { NextResponse } from 'next/server';
import { resolveAuthorizedBranchFilter } from '@/server/auth/rbac';
import { getServerEnvConfig } from '@/server/config/env';
import { createFinancialEcosystemServiceFromEnv } from '@/server/finance/financial-ecosystem-service';
import { withAdminRoute } from '@/server/http/guard';

export async function GET(req: Request) {
  return withAdminRoute(req, { permission: 'payment.view' }, async ({ session }) => {
    const url = new URL(req.url);
    const branchFilter = resolveAuthorizedBranchFilter(session, url.searchParams.get('branchId'));
    const periodStart = url.searchParams.get('periodStart') || undefined;
    const periodEnd = url.searchParams.get('periodEnd') || undefined;
    const cfg = getServerEnvConfig();
    const svc = createFinancialEcosystemServiceFromEnv(cfg.supabaseUrl, cfg.supabaseServiceRoleKey);
    const accounting = await svc.getAccountingOverview(branchFilter, periodStart, periodEnd);
    return NextResponse.json({ accounting });
  });
}
