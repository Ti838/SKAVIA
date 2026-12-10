import { NextResponse } from 'next/server';
import { z } from 'zod';
import { withAdminRoute } from '@/server/http/guard';

const TransitionSchema = z.object({
  action: z.enum(['update_draft', 'submit_for_review', 'return_to_draft', 'approve', 'publish', 'retire']),
  legalReviewReference: z.string().trim().min(6).max(500).optional(),
  effectiveAt: z.string().datetime().optional(),
  policyCode: z.string().trim().regex(/^[A-Z0-9_-]{2,80}$/).optional(),
  version: z.string().trim().min(1).max(40).optional(),
  languageCode: z.string().trim().regex(/^[a-z]{2}(-[A-Z]{2})?$/).optional(),
  audience: z.enum(['all', 'customer', 'worker', 'business', 'team_leader', 'admin', 'staff']).optional(),
  jurisdiction: z.string().trim().min(2).max(80).optional(),
  title: z.string().trim().min(3).max(240).optional(),
  summary: z.string().trim().max(4000).optional(),
  bodyMarkdown: z.string().min(20).max(200_000).optional(),
  isMandatory: z.boolean().optional(),
  requiresReacceptance: z.boolean().optional(),
});

export async function PATCH(req: Request, context: { params: Promise<{ id: string }> }) {
  return withAdminRoute(
    req,
    { permission: 'system.settings.manage', requirePrimarySuperAdmin: true, requireStepUp: true },
    async ({ session, repo, ipAddress, correlationId }) => {
      const { id } = await context.params;
      const input = TransitionSchema.parse(await req.json());
      if (input.action === 'update_draft') {
        const draft = z.object({
          policyCode: z.string().trim().regex(/^[A-Z0-9_-]{2,80}$/),
          version: z.string().trim().min(1).max(40),
          languageCode: z.string().trim().regex(/^[a-z]{2}(-[A-Z]{2})?$/),
          audience: z.enum(['all', 'customer', 'worker', 'business', 'team_leader', 'admin', 'staff']),
          jurisdiction: z.string().trim().min(2).max(80),
          title: z.string().trim().min(3).max(240),
          summary: z.string().trim().max(4000).default(''),
          bodyMarkdown: z.string().min(20).max(200_000),
          isMandatory: z.boolean(),
          requiresReacceptance: z.boolean(),
        }).parse(input);
        const policy = await repo.updateLegalPolicyDraft({ policyDocumentId: id, ...draft });
        await repo.writeAuditLog({
          userId: session.userId,
          action: 'legal.policy.draft.updated',
          entityType: 'legal_policy_document',
          entityId: id,
          details: { policy_code: policy.policy_code, version: policy.version, correlation_id: correlationId },
          ipAddress,
        });
        return NextResponse.json({ policy });
      }
      if (input.action === 'approve' && !input.legalReviewReference) {
        return NextResponse.json({ error: 'A counsel review reference is required.' }, { status: 400 });
      }
      if (input.action === 'publish' && !input.effectiveAt) {
        return NextResponse.json({ error: 'An effective date is required.' }, { status: 400 });
      }
      const policy = await repo.transitionLegalPolicy({
        policyDocumentId: id,
        action: input.action,
        actorUserId: session.userId,
        legalReviewReference: input.legalReviewReference,
        effectiveAt: input.effectiveAt,
      });
      await repo.writeAuditLog({
        userId: session.userId,
        action: `legal.policy.${input.action}`,
        entityType: 'legal_policy_document',
        entityId: id,
        details: { policy_code: policy.policy_code, version: policy.version, correlation_id: correlationId },
        ipAddress,
      });
      return NextResponse.json({ policy });
    }
  );
}
