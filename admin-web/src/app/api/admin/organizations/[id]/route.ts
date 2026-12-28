import { createClient } from '@supabase/supabase-js';
import { NextResponse } from 'next/server';
import { z } from 'zod';
import { recordAdminAudit } from '@/server/audit/logger';
import { AuthorizationError, assertAuthorized } from '@/server/auth/rbac';
import { getServerEnvConfig } from '@/server/config/env';
import { withAdminRoute } from '@/server/http/guard';

const OrgGovernanceSchema = z.object({
  verificationStatus: z.enum(['Pending', 'Verified', 'Rejected', 'Suspended']).optional(),
  isActive: z.boolean().optional(),
  reason: z.string().trim().min(2).max(500).optional(),
});

export async function PATCH(
  req: Request,
  context: { params: Promise<{ id: string }> }
) {
  const { id } = await context.params;
  return withAdminRoute(req, {}, async ({ session, repo, correlationId, ipAddress }) => {
    const input = OrgGovernanceSchema.parse(await req.json());
    const isSuspending = input.isActive === false || input.verificationStatus === 'Suspended';

    assertAuthorized(session, {
      permission: isSuspending ? 'customer.suspend' : 'customer.update',
      requireStepUp: true,
    });

    const cfg = getServerEnvConfig();
    if (cfg.isTestHarness || !cfg.supabaseUrl || !cfg.supabaseServiceRoleKey) {
      return NextResponse.json(
        { error: 'Organization governance requires live Supabase configuration.' },
        { status: 503 }
      );
    }

    const db = createClient(cfg.supabaseUrl, cfg.supabaseServiceRoleKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    });

    const { data: existing, error: fetchErr } = await db
      .from('organization_profiles')
      .select('organization_id, branch_id, owner_user_id, verification_status, is_active')
      .eq('organization_id', id)
      .maybeSingle();

    if (fetchErr || !existing) {
      return NextResponse.json({ error: 'Organization not found.' }, { status: 404 });
    }

    if (session.branchScoped) {
      const allowed = session.assignedBranches.map((b) => b.branch_id);
      if (!existing.branch_id || !allowed.includes(existing.branch_id)) {
        throw new AuthorizationError(
          'BRANCH_SCOPE_VIOLATION',
          'Organization is outside your assigned branches.',
          403
        );
      }
    }

    const patch: Record<string, unknown> = { updated_at: new Date().toISOString() };
    if (input.verificationStatus !== undefined) {
      patch.verification_status = input.verificationStatus;
    }
    if (input.isActive !== undefined) {
      patch.is_active = input.isActive;
    }

    const { data: updated, error: updateErr } = await db
      .from('organization_profiles')
      .update(patch)
      .eq('organization_id', id)
      .select('*')
      .single();

    if (updateErr) {
      return NextResponse.json({ error: updateErr.message }, { status: 500 });
    }

    await recordAdminAudit(repo, {
      userId: session.userId,
      action: isSuspending ? 'organization.suspended' : 'organization.updated',
      entityType: 'organization_profile',
      entityId: id,
      details: {
        verification_status: input.verificationStatus ?? existing.verification_status,
        is_active: input.isActive ?? existing.is_active,
        reason: input.reason ?? null,
      },
      ipAddress,
      correlationId,
    });

    return NextResponse.json({ organization: updated });
  });
}
