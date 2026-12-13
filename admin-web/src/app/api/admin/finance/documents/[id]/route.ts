import { NextResponse } from 'next/server';
import { z } from 'zod';
import { resolveAuthorizedBranchFilter } from '@/server/auth/rbac';
import { recordAdminAudit } from '@/server/audit/logger';
import { getServerEnvConfig } from '@/server/config/env';
import { createFinancialEcosystemServiceFromEnv } from '@/server/finance/financial-ecosystem-service';
import { withAdminRoute } from '@/server/http/guard';

const EmailDocSchema = z.object({
  action: z.literal('email'),
  recipientEmail: z.string().email(),
  recipientName: z.string().trim().min(2).max(150),
});

export async function GET(req: Request, context: { params: Promise<{ id: string }> }) {
  return withAdminRoute(req, { permission: 'payment.view' }, async ({ session, repo, correlationId, ipAddress }) => {
    const { id } = await context.params;
    const url = new URL(req.url);
    const layout = url.searchParams.get('layout') === 'thermal80' ? 'thermal80' : 'a4';
    const branchFilter = resolveAuthorizedBranchFilter(session, null);
    const cfg = getServerEnvConfig();
    const svc = createFinancialEcosystemServiceFromEnv(cfg.supabaseUrl, cfg.supabaseServiceRoleKey);

    const rendered = await svc.renderDocumentPdfById({
      documentId: id,
      actorUserId: session.userId,
      authorizedBranchFilter: branchFilter,
      layout,
    });

    await recordAdminAudit(repo, {
      userId: session.userId,
      action: 'finance.document.pdf_downloaded',
      entityType: 'financial_document',
      entityId: String(rendered.doc.document_id),
      details: { document_number: rendered.documentNumber, layout },
      ipAddress,
      correlationId,
    });

    return new NextResponse(new Uint8Array(rendered.pdf), {
      status: 200,
      headers: {
        'Content-Type': 'application/pdf',
        'Content-Disposition': `attachment; filename="${rendered.documentNumber}.pdf"`,
        'Cache-Control': 'no-store',
      },
    });
  });
}

export async function POST(req: Request, context: { params: Promise<{ id: string }> }) {
  return withAdminRoute(req, { permission: 'payment.view' }, async ({ session, repo, correlationId, ipAddress }) => {
    const { id } = await context.params;
    const parsed = EmailDocSchema.parse(await req.json());
    const cfg = getServerEnvConfig();
    const svc = createFinancialEcosystemServiceFromEnv(cfg.supabaseUrl, cfg.supabaseServiceRoleKey);
    const branchFilter = resolveAuthorizedBranchFilter(session, null);

    await svc.renderDocumentPdfById({ documentId: id, actorUserId: session.userId, authorizedBranchFilter: branchFilter });
    const emailResult = await svc.emailDocumentById({
      documentId: id,
      recipientEmail: parsed.recipientEmail,
      recipientName: parsed.recipientName,
      actorUserId: session.userId,
    });

    await recordAdminAudit(repo, {
      userId: session.userId,
      action: 'finance.document.emailed',
      entityType: 'financial_document',
      entityId: id,
      details: { status: emailResult.status, provider: emailResult.provider },
      ipAddress,
      correlationId,
    });
    return NextResponse.json({ emailResult });
  });
}

