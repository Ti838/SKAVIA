import { NextResponse } from 'next/server';
import { AuthorizationError, assertAuthorized } from '@/server/auth/rbac';
import { recordAdminAudit } from '@/server/audit/logger';
import { withAdminRoute } from '@/server/http/guard';

export async function POST(
  req: Request,
  context: { params: Promise<{ id: string }> }
) {
  const { id } = await context.params;
  return withAdminRoute(
    req,
    { permission: 'payment.refund.approve', requireStepUp: true },
    async ({ session, repo, correlationId, ipAddress }) => {
      const refund = await repo.getRefundAuthorizationTarget(id);
      if (!refund) {
        throw new AuthorizationError('NOT_FOUND', 'Refund request not found.', 404);
      }

      assertAuthorized(session, {
        permission: 'payment.refund.approve',
        requireStepUp: true,
        targetBranchId: refund.branchId,
      });

      const detail = await repo.reconcileApprovedRefund(id);
      await recordAdminAudit(repo, {
        userId: session.userId,
        action: 'finance.refund.gateway_reconciled',
        entityType: 'refund_request',
        entityId: id,
        details: { detail },
        ipAddress,
        correlationId,
      });

      return NextResponse.json({ refund: { refund_id: id, detail } });
    }
  );
}
