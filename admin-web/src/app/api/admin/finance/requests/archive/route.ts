import { NextResponse } from 'next/server';
import { z } from 'zod';
import type { PermissionKey } from '@/lib/contracts';
import { recordAdminAudit } from '@/server/audit/logger';
import { assertAuthorized, AuthorizationError } from '@/server/auth/rbac';
import { withAdminRoute } from '@/server/http/guard';

const FinanceRequestArchiveSchema = z.object({
  requestType: z.enum(['approval', 'payout', 'refund']),
  entityId: z.string().trim().min(1).max(128),
  action: z.enum(['archive', 'restore']),
});

function requiredPermission(
  requestType: 'approval' | 'payout' | 'refund',
  actionType: string | null
): PermissionKey {
  if (requestType === 'payout') return 'payout.approve';
  if (requestType === 'refund') return 'payment.refund.approve';
  switch (actionType) {
    case 'PAYOUT_APPROVAL':
      return 'payout.approve';
    case 'REFUND_APPROVAL':
      return 'payment.refund.approve';
    case 'COMMISSION_CHANGE':
      return 'commission.manage';
    case 'SYSTEM_CONFIG':
      return 'system.settings.manage';
    default:
      throw new AuthorizationError(
        'UNSUPPORTED_APPROVAL_ACTION',
        'This approval type cannot be archived through this endpoint.',
        409
      );
  }
}

export async function POST(req: Request) {
  return withAdminRoute(
    req,
    { permission: 'payment.view', requireStepUp: true },
    async ({ session, repo, correlationId, ipAddress }) => {
      const input = FinanceRequestArchiveSchema.parse(await req.json());
      const target = await repo.getFinanceRequestArchiveTarget(
        input.requestType,
        input.entityId
      );
      if (!target) {
        throw new AuthorizationError('NOT_FOUND', 'Finance request not found.', 404);
      }

      const archiving = input.action === 'archive';
      if (archiving && target.archivedAt) {
        throw new AuthorizationError('REQUEST_ALREADY_ARCHIVED', 'Finance request is already archived.', 409);
      }
      if (!archiving && !target.archivedAt) {
        throw new AuthorizationError('REQUEST_NOT_ARCHIVED', 'Finance request is not archived.', 409);
      }

      assertAuthorized(session, {
        permission: requiredPermission(input.requestType, target.actionType),
        requireStepUp: true,
        targetBranchId: target.branchId,
      });

      if (archiving && target.relatedApprovalId) {
        const linkedApproval = await repo.getApprovalRequestById(target.relatedApprovalId);
        if (linkedApproval?.status === 'Pending' && !linkedApproval.archived_at) {
          throw new AuthorizationError(
            'LINKED_APPROVAL_ACTIVE',
            'Archive the linked maker-checker approval first.',
            409
          );
        }
      }

      const archived = await repo.archiveFinanceRequest({
        requestType: input.requestType,
        entityId: input.entityId,
        actorUserId: session.userId,
        archived: archiving,
        expectedStatus: target.status,
      });
      if (!archived) {
        throw new AuthorizationError(
          'FINANCE_REQUEST_CHANGED',
          'Finance request changed before the archive action completed. Refresh and try again.',
          409
        );
      }

      await recordAdminAudit(repo, {
        userId: session.userId,
        action: archiving ? 'finance.request.archived' : 'finance.request.restored',
        entityType: `finance_${input.requestType}`,
        entityId: input.entityId,
        details: { status: target.status, action_type: target.actionType },
        ipAddress,
        correlationId,
      });

      return NextResponse.json({ archived: archiving });
    }
  );
}
