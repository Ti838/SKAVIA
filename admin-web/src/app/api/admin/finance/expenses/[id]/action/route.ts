import { NextResponse } from 'next/server';
import { z } from 'zod';
import { resolveAuthorizedBranchFilter } from '@/server/auth/rbac';
import { recordAdminAudit } from '@/server/audit/logger';
import { getServerEnvConfig } from '@/server/config/env';
import { createFinancialEcosystemServiceFromEnv } from '@/server/finance/financial-ecosystem-service';
import { withAdminRoute } from '@/server/http/guard';

const ExpenseActionSchema = z.object({
  action: z.enum(['approve', 'reject', 'mark_paid']),
  notes: z.string().trim().max(500).optional(),
  externalReference: z.string().trim().max(120).optional(),
});

export async function POST(req: Request, context: { params: Promise<{ id: string }> }) {
  return withAdminRoute(req, { permission: 'payout.approve', requireStepUp: true }, async ({ session, repo, correlationId, ipAddress }) => {
    const { id } = await context.params;
    const parsed = ExpenseActionSchema.parse(await req.json());
    const branchFilter = resolveAuthorizedBranchFilter(session, null);
    const cfg = getServerEnvConfig();
    const svc = createFinancialEcosystemServiceFromEnv(cfg.supabaseUrl, cfg.supabaseServiceRoleKey);

    const expenses = await svc.listExpenses(branchFilter);
    if (branchFilter && !expenses.some((e) => String(e.expense_id) === id)) {
      return NextResponse.json({ error: 'Expense not found inside your branch scope.' }, { status: 404 });
    }

    const expense = await svc.transitionExpense({
      expenseId: id,
      action: parsed.action,
      actorUserId: session.userId,
      notes: parsed.notes,
      externalReference: parsed.externalReference,
    });

    await recordAdminAudit(repo, {
      userId: session.userId,
      action: `finance.expense.${parsed.action}`,
      entityType: 'expense',
      entityId: id,
      details: { status: expense.status, externalReference: parsed.externalReference ?? null },
      ipAddress,
      correlationId,
    });
    return NextResponse.json({ expense });
  });
}
