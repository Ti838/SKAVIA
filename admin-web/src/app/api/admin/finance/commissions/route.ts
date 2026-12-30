import { NextResponse } from 'next/server';
import { CashCommissionReceiptSchema } from '@/lib/contracts';
import { assertAuthorized, resolveAuthorizedBranchFilter } from '@/server/auth/rbac';
import { recordAdminAudit } from '@/server/audit/logger';
import { CashCommissionRejectedError } from '@/server/db/stores/finance-payouts-store';
import { withAdminRoute } from '@/server/http/guard';

/** Specialists who still owe commission from cash jobs. */
export async function GET(req: Request) {
  return withAdminRoute(req, { permission: 'payment.view' }, async ({ session, repo }) => {
    const branchFilter = resolveAuthorizedBranchFilter(
      session,
      new URL(req.url).searchParams.get('branchId')
    );
    return NextResponse.json({ dues: await repo.listCashCommissionDues(branchFilter) });
  });
}

/** Records money a specialist sent to the company by hand. Guarded like payout settlement. */
export async function POST(req: Request) {
  return withAdminRoute(
    req,
    { permission: 'payout.approve', requireStepUp: true },
    async ({ session, repo, correlationId, ipAddress }) => {
      const input = CashCommissionReceiptSchema.parse(await req.json());
      if (session.branchScoped) {
        const workers = await repo.listWorkers({
          branchFilter: null,
          workerProfileId: input.workerProfileId,
        });
        assertAuthorized(session, {
          permission: 'payout.approve',
          requireStepUp: true,
          targetBranchId: workers[0]?.branch_id ?? null,
        });
      }

      let receipt;
      try {
        receipt = await repo.recordCashCommissionReceipt({ ...input, actorUserId: session.userId });
      } catch (error) {
        if (!(error instanceof CashCommissionRejectedError)) throw error;
        return NextResponse.json(
          { error: { code: 'COMMISSION_RECEIPT_REJECTED', message: error.message, correlationId } },
          { status: 400 }
        );
      }

      if (!receipt.already_recorded) {
        await recordAdminAudit(repo, {
          userId: session.userId,
          action: 'finance.commission.received',
          entityType: 'worker_profile',
          entityId: input.workerProfileId,
          details: {
            amount: receipt.amount,
            method: input.method,
            reference: input.reference,
            ledger_id: receipt.ledger_id,
          },
          ipAddress,
          correlationId,
        });
      }

      return NextResponse.json({ receipt });
    }
  );
}
