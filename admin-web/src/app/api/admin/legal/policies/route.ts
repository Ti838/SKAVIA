import { NextResponse } from 'next/server';
import { z } from 'zod';
import { withAdminRoute } from '@/server/http/guard';

const CreatePolicySchema = z.object({
  policyCode: z.string().trim().regex(/^[A-Z0-9_-]{2,80}$/),
  version: z.string().trim().min(1).max(40),
  languageCode: z.string().trim().regex(/^[a-z]{2}(-[A-Z]{2})?$/),
  audience: z.enum(['all', 'customer', 'worker', 'business', 'team_leader', 'admin', 'staff']),
  jurisdiction: z.string().trim().min(2).max(80),
  title: z.string().trim().min(3).max(240),
  summary: z.string().trim().max(4000).default(''),
  bodyMarkdown: z.string().min(20).max(200_000),
  isMandatory: z.boolean().default(true),
  requiresReacceptance: z.boolean().default(true),
});

export async function GET(req: Request) {
  return withAdminRoute(
    req,
    { permission: 'system.settings.manage', requirePrimarySuperAdmin: true, requireStepUp: true },
    async ({ repo }) => NextResponse.json({ policies: await repo.listLegalPolicies() })
  );
}

export async function POST(req: Request) {
  return withAdminRoute(
    req,
    { permission: 'system.settings.manage', requirePrimarySuperAdmin: true, requireStepUp: true },
    async ({ session, repo, ipAddress, correlationId }) => {
      const input = CreatePolicySchema.parse(await req.json());
      const policy = await repo.createLegalPolicy({ ...input, actorUserId: session.userId });
      await repo.writeAuditLog({
        userId: session.userId,
        action: 'legal.policy.draft.created',
        entityType: 'legal_policy_document',
        entityId: policy.policy_document_id,
        details: { policy_code: policy.policy_code, version: policy.version, correlation_id: correlationId },
        ipAddress,
      });
      return NextResponse.json({ policy }, { status: 201 });
    }
  );
}
