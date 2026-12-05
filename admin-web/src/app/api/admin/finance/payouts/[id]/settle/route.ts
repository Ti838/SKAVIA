import { NextResponse } from 'next/server';
import { PayoutSettleSchema } from '@/lib/contracts';
import { assertAuthorized } from '@/server/auth/rbac';
import { recordAdminAudit } from '@/server/audit/logger';
import { withAdminRoute } from '@/server/http/guard';

export async function POST(
  req: Request,
  context: { params: Promise<{ id: string }> }
) {
  const { id } = await context.params;
  return withAdminRoute(
    req,
    { permission: 'payout.approve', requireStepUp: true },
    async ({ session, repo, correlationId, ipAddress }) => {
      const input = PayoutSettleSchema.parse(await req.json());
      if (session.branchScoped) {
        const fin = await repo.getFinanceSnapshot(null);
        const targetPayout = fin.payoutRequests.find((p) => p.payout_id === id);
        const workers = targetPayout
          ? await repo.listWorkers({
              branchFilter: null,
              workerProfileId: targetPayout.worker_profile_id,
            })
          : [];
        assertAuthorized(session, {
          permission: 'payout.approve',
          requireStepUp: true,
          targetBranchId: workers[0]?.branch_id ?? null,
        });
      }
      const settled = await repo.settlePayoutRequest({
        payoutId: id,
        actorUserId: session.userId,
        gatewayPayoutRef: input.gatewayPayoutRef,
        notes: input.notes,
      });

      await recordAdminAudit(repo, {
        userId: session.userId,
        action: 'finance.payout.disbursed',
        entityType: 'payout_request',
        entityId: id,
        details: {
          gateway_payout_ref: settled.gateway_payout_ref,
          settled_earnings_count: settled.settled_earnings_count,
          notes: input.notes ?? null,
        },
        ipAddress,
        correlationId,
      });

      return NextResponse.json({ payout: settled });
    }
  );
}
