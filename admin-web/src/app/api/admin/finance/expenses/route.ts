import { NextResponse } from 'next/server';
import { z } from 'zod';
import { resolveAuthorizedBranchFilter } from '@/server/auth/rbac';
import { recordAdminAudit } from '@/server/audit/logger';
import { getServerEnvConfig } from '@/server/config/env';
import { createFinancialEcosystemServiceFromEnv } from '@/server/finance/financial-ecosystem-service';
import { withAdminRoute } from '@/server/http/guard';

const CreateExpenseSchema = z.object({
  branchId: z.string().uuid().nullable().optional(),
  category: z.enum(['Operations', 'Support', 'GatewayFee', 'Marketing', 'Infrastructure', 'StaffPayroll', 'RefundAbsorption', 'OfficeSupplies', 'Other']),
  vendorName: z.string().trim().min(2).max(150),
  description: z.string().trim().min(4).max(1000),
  amountBdt: z.number().positive().max(10_000_000),
  taxBdt: z.number().min(0).max(5_000_000).optional(),
  paymentMethod: z.enum(['BankTransfer', 'bKash', 'Nagad', 'Cash', 'CorporateCard', 'GatewayDeduction']).default('BankTransfer'),
  externalReference: z.string().trim().max(120).nullable().optional(),
  idempotencyKey: z.string().trim().min(6).max(120),
});

export async function GET(req: Request) {
  return withAdminRoute(req, { permission: 'payment.view' }, async ({ session }) => {
    const url = new URL(req.url);
    const branchFilter = resolveAuthorizedBranchFilter(session, url.searchParams.get('branchId'));
    const status = url.searchParams.get('status');
    const cfg = getServerEnvConfig();
    const svc = createFinancialEcosystemServiceFromEnv(cfg.supabaseUrl, cfg.supabaseServiceRoleKey);
    const expenses = await svc.listExpenses(branchFilter, status);
    return NextResponse.json({ expenses });
  });
}

export async function POST(req: Request) {
  return withAdminRoute(
    req,
    { permission: 'payout.request', requireStepUp: true },
    async ({ session, repo, correlationId, ipAddress }) => {
      const parsed = CreateExpenseSchema.parse(await req.json());
      const branchFilter = resolveAuthorizedBranchFilter(session, parsed.branchId ?? null);
      if (branchFilter && parsed.branchId && !branchFilter.includes(parsed.branchId)) {
        return NextResponse.json({ error: 'Selected branch is outside your authorization scope.' }, { status: 403 });
      }
      const cfg = getServerEnvConfig();
      const svc = createFinancialEcosystemServiceFromEnv(cfg.supabaseUrl, cfg.supabaseServiceRoleKey);
      const expense = await svc.createExpense({
        branchId: parsed.branchId ?? (branchFilter && branchFilter.length === 1 ? branchFilter[0] : null),
        category: parsed.category,
        vendorName: parsed.vendorName,
        description: parsed.description,
        amountBdt: parsed.amountBdt,
        taxBdt: parsed.taxBdt,
        paymentMethod: parsed.paymentMethod,
        externalReference: parsed.externalReference,
        submittedBy: session.userId,
        idempotencyKey: parsed.idempotencyKey,
      });

      await recordAdminAudit(repo, {
        userId: session.userId,
        action: 'finance.expense.submitted',
        entityType: 'expense',
        entityId: String(expense.expense_id),
        details: { expense_number: expense.expense_number, amount_bdt: expense.amount_bdt, category: expense.category },
        ipAddress,
        correlationId,
      });

      return NextResponse.json({ expense }, { status: 201 });
    }
  );
}
