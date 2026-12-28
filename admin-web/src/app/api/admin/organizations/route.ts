import { createClient } from '@supabase/supabase-js';
import { NextResponse } from 'next/server';
import { resolveAuthorizedBranchFilter } from '@/server/auth/rbac';
import { getServerEnvConfig } from '@/server/config/env';
import { withAdminRoute } from '@/server/http/guard';

export async function GET(req: Request) {
  return withAdminRoute(req, { permission: 'customer.view' }, async ({ session }) => {
    const cfg = getServerEnvConfig();
    if (cfg.isTestHarness || !cfg.supabaseUrl || !cfg.supabaseServiceRoleKey) {
      return NextResponse.json({ organizations: [] });
    }

    const url = new URL(req.url);
    const branchFilter = resolveAuthorizedBranchFilter(
      session,
      url.searchParams.get('branchId')
    );
    const status = url.searchParams.get('status')?.trim() || '';
    const search = url.searchParams.get('search')?.trim() || '';

    const db = createClient(cfg.supabaseUrl, cfg.supabaseServiceRoleKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    });

    let query = db
      .from('organization_profiles')
      .select(
        'organization_id, owner_user_id, name, legal_name, trade_license, tax_bin, branch_id, verification_status, is_active, created_at, organization_members(member_id, user_id, org_role, status, joined_at)'
      )
      .order('created_at', { ascending: false })
      .limit(200);

    if (branchFilter && branchFilter.length > 0) {
      query = query.in('branch_id', branchFilter);
    }
    if (status && status !== 'All') {
      query = query.eq('verification_status', status);
    }
    if (search) {
      query = query.or(
        `name.ilike.%${search}%,legal_name.ilike.%${search}%,trade_license.ilike.%${search}%`
      );
    }

    const { data, error } = await query;
    if (error) {
      return NextResponse.json({ error: error.message }, { status: 500 });
    }

    return NextResponse.json({ organizations: data ?? [] });
  });
}
