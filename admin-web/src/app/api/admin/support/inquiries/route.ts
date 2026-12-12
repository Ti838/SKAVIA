import { NextResponse } from 'next/server';
import { z } from 'zod';
import { recordAdminAudit } from '@/server/audit/logger';
import {
  AuthorizationError,
  resolveAuthorizedBranchFilter,
} from '@/server/auth/rbac';
import { withAdminRoute } from '@/server/http/guard';

export async function GET(req: Request) {
  return withAdminRoute(req, { permission: 'complaint.view' }, async ({ session, repo }) => {
    const url = new URL(req.url);
    const inquiries = await repo.listContactInquiries({
      branchFilter: resolveAuthorizedBranchFilter(session, null),
      status: url.searchParams.get('status') || undefined,
    });
    return NextResponse.json({ inquiries });
  });
}

const UpdateInquirySchema = z.object({
  inquiryId: z.string().uuid(),
  status: z.enum(['New', 'InReview', 'Responded', 'Closed']),
});

export async function PATCH(req: Request) {
  return withAdminRoute(
    req,
    { permission: 'complaint.manage' },
    async ({ session, repo, correlationId, ipAddress }) => {
      const input = UpdateInquirySchema.parse(await req.json());
      const inquiry = await repo.updateContactInquiryStatus(
        input.inquiryId,
        input.status,
        resolveAuthorizedBranchFilter(session, null)
      );
      if (!inquiry) {
        throw new AuthorizationError(
          'INQUIRY_NOT_FOUND',
          'Contact inquiry not found within your authorized branch scope.',
          404
        );
      }

      await recordAdminAudit(repo, {
        userId: session.userId,
        action: 'support.inquiry.updated',
        entityType: 'contact_inquiry',
        entityId: input.inquiryId,
        details: { status: input.status },
        ipAddress,
        correlationId,
      });

      return NextResponse.json({ inquiry });
    }
  );
}
