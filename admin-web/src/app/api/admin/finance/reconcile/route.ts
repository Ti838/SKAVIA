import { NextResponse } from 'next/server';
import { RunReconciliationSchema } from '@/lib/contracts';
import { resolveAuthorizedBranchFilter } from '@/server/auth/rbac';
import { recordAdminAudit } from '@/server/audit/logger';
import { withAdminRoute } from '@/server/http/guard';

export async function POST(req: Request) {
  return withAdminRoute(
    req,
    { permission: 'payout.approve', requireStepUp: true },
    async ({ session, repo, correlationId, ipAddress }) => {
      let body: Record<string, unknown> = {};
      try {
        body = (await req.json()) as Record<string, unknown>;
      } catch {
        body = {};
      }
      const parsed = RunReconciliationSchema.parse(body);
      const branchFilter = resolveAuthorizedBranchFilter(
        session,
        parsed.branchId ?? null
      );

      const result = await repo.runReconciliation(session.userId, {
        periodStart: parsed.periodStart,
        periodEnd: parsed.periodEnd,
        branchFilter,
      });

      await recordAdminAudit(repo, {
        userId: session.userId,
        action: 'finance.reconciliation.executed',
        entityType: 'reconciliation_run',
        entityId: result.run_id,
        details: { ...result, branchFilter },
        ipAddress,
        correlationId,
      });

      return NextResponse.json({ reconciliation: result });
    }
  );
}
