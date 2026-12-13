import { NextResponse } from 'next/server';
import { getServerEnvConfig } from '@/server/config/env';
import { createFinancialEcosystemServiceFromEnv } from '@/server/finance/financial-ecosystem-service';

export async function GET(_req: Request, context: { params: Promise<{ token: string }> }) {
  const { token } = await context.params;
  const cfg = getServerEnvConfig();
  if (!cfg.supabaseUrl || !cfg.supabaseServiceRoleKey) {
    return NextResponse.json({ verified: false, error: 'Verification service unconfigured.' }, { status: 503 });
  }
  const svc = createFinancialEcosystemServiceFromEnv(cfg.supabaseUrl, cfg.supabaseServiceRoleKey);
  const result = await svc.verifyPublicDocument(decodeURIComponent(token));
  return NextResponse.json(result, {
    status: result.verified ? 200 : 404,
    headers: { 'Cache-Control': 'no-store' },
  });
}
