import { NextResponse } from 'next/server';
import { z } from 'zod';
import { resolveAuthorizedBranchFilter } from '@/server/auth/rbac';
import { recordAdminAudit } from '@/server/audit/logger';
import { getServerEnvConfig } from '@/server/config/env';
import { createFinancialEcosystemServiceFromEnv } from '@/server/finance/financial-ecosystem-service';
import { withAdminRoute } from '@/server/http/guard';

const IssueDocumentSchema = z.object({
  documentType: z.enum(['quotation', 'agreement_summary', 'earnings_statement', 'branch_statement']),
  branchId: z.string().uuid().nullable().optional(),
  ownerUserId: z.string().trim().max(120).nullable().optional(),
  counterpartyUserId: z.string().trim().max(120).nullable().optional(),
  serviceRequestId: z.string().uuid().nullable().optional(),
  projectId: z.string().uuid().nullable().optional(),
  ownerName: z.string().trim().min(2).max(150),
  counterpartyName: z.string().trim().max(150).nullable().optional(),
  subtotalBdt: z.number().nonnegative().max(50_000_000),
  platformFeeBdt: z.number().nonnegative().max(25_000_000).optional(),
  taxBdt: z.number().nonnegative().max(25_000_000).optional(),
  totalBdt: z.number().positive().max(50_000_000),
  notes: z.string().trim().max(1000).nullable().optional(),
  lineItems: z.array(z.object({
    description: z.string().trim().min(2).max(240),
    quantity: z.number().positive().optional(),
    unitPriceBdt: z.number().nonnegative().optional(),
    lineTotalBdt: z.number().nonnegative(),
  })).min(1).max(30),
  idempotencyKey: z.string().trim().min(6).max(160).optional(),
});

export async function GET(req: Request) {
  return withAdminRoute(req, { permission: 'payment.view' }, async ({ session }) => {
    const url = new URL(req.url);
    const branchFilter = resolveAuthorizedBranchFilter(session, url.searchParams.get('branchId'));
    const documentType = url.searchParams.get('documentType');
    const status = url.searchParams.get('status');
    const cfg = getServerEnvConfig();
    const svc = createFinancialEcosystemServiceFromEnv(cfg.supabaseUrl, cfg.supabaseServiceRoleKey);
    const documents = await svc.listFinancialDocuments({ branchFilter, documentType, status });
    return NextResponse.json({ documents });
  });
}

export async function POST(req: Request) {
  return withAdminRoute(
    req,
    { permission: 'report.view', requireStepUp: true },
    async ({ session, repo, correlationId, ipAddress }) => {
      const parsed = IssueDocumentSchema.parse(await req.json());
      const branchFilter = resolveAuthorizedBranchFilter(session, parsed.branchId ?? null);
      if (branchFilter && parsed.branchId && !branchFilter.includes(parsed.branchId)) {
        return NextResponse.json({ error: 'Selected branch is outside your authorization scope.' }, { status: 403 });
      }
      const cfg = getServerEnvConfig();
      const svc = createFinancialEcosystemServiceFromEnv(cfg.supabaseUrl, cfg.supabaseServiceRoleKey);
      const result = await svc.issueCustomDocument({
        documentType: parsed.documentType,
        branchId: parsed.branchId ?? (branchFilter && branchFilter.length === 1 ? branchFilter[0] : null),
        ownerUserId: parsed.ownerUserId,
        counterpartyUserId: parsed.counterpartyUserId,
        serviceRequestId: parsed.serviceRequestId,
        projectId: parsed.projectId,
        subtotalBdt: parsed.subtotalBdt,
        platformFeeBdt: parsed.platformFeeBdt,
        taxBdt: parsed.taxBdt,
        totalBdt: parsed.totalBdt,
        notes: parsed.notes,
        ownerName: parsed.ownerName,
        counterpartyName: parsed.counterpartyName,
        issuedBy: session.userId,
        lineItems: parsed.lineItems,
        idempotencyKey: parsed.idempotencyKey,
      });

      await recordAdminAudit(repo, {
        userId: session.userId,
        action: 'finance.document.issued',
        entityType: 'financial_document',
        entityId: String(result.document.document_id),
        details: { document_number: result.document.document_number, document_type: parsed.documentType },
        ipAddress,
        correlationId,
      });

      return NextResponse.json({ document: result.document }, { status: 201 });
    }
  );
}
