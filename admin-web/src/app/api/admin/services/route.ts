import { NextResponse } from 'next/server';
import { ServiceManageSchema } from '@/lib/contracts';
import { assertAuthorized, resolveAuthorizedBranchFilter } from '@/server/auth/rbac';
import { recordAdminAudit } from '@/server/audit/logger';
import { withAdminRoute } from '@/server/http/guard';

export async function GET(req: Request) {
  return withAdminRoute(req, { permission: 'service.view' }, async ({ session, repo }) => {
    const url = new URL(req.url);
    const branchFilter = resolveAuthorizedBranchFilter(
      session,
      url.searchParams.get('branchId')
    );
    const taxonomy = await repo.getServiceTaxonomy();

    if (branchFilter) {
      const scopedCategories = taxonomy.categories.filter(
        (c) => c.branch_id && branchFilter.includes(c.branch_id)
      );
      const allowedCatIds = new Set(scopedCategories.map((c) => c.category_id));
      const scopedServices = taxonomy.services.filter((s) =>
        allowedCatIds.has(s.category_id)
      );
      const scopedServiceIds = new Set(scopedServices.map((s) => s.service_id));
      const scopedSkills = taxonomy.skills.filter(
        (sk) =>
          (sk.category_id && allowedCatIds.has(sk.category_id)) ||
          (sk.service_id && scopedServiceIds.has(sk.service_id))
      );
      return NextResponse.json({
        taxonomy: {
          categories: scopedCategories,
          services: scopedServices,
          skills: scopedSkills,
        },
      });
    }

    return NextResponse.json({ taxonomy });
  });
}

export async function POST(req: Request) {
  return withAdminRoute(req, { permission: 'service.view' }, async ({ session, repo, correlationId, ipAddress }) => {
    const input = ServiceManageSchema.parse(await req.json());
    const currentTaxonomy = await repo.getServiceTaxonomy();

    if (input.type === 'category') {
      const existingCategory = input.id
        ? currentTaxonomy.categories.find((c) => c.category_id === input.id)
        : undefined;
      if (input.id && !existingCategory) {
        return NextResponse.json(
          { error: { code: 'NOT_FOUND', message: 'Category not found.', correlationId } },
          { status: 404 }
        );
      }
      const sourceBranchId = existingCategory?.branch_id ?? null;
      const targetBranchId = input.branchId ?? sourceBranchId;

      if (session.branchScoped || sourceBranchId || targetBranchId) {
        if (sourceBranchId) {
          assertAuthorized(session, {
            permission: session.branchScoped ? 'service.branch.manage' : 'service.manage',
            targetBranchId: sourceBranchId,
          });
        }
        assertAuthorized(session, {
          permission: session.branchScoped ? 'service.branch.manage' : 'service.manage',
          targetBranchId,
        });
      } else {
        assertAuthorized(session, { permission: 'service.manage' });
      }
    } else if (session.branchScoped) {
      let existingCatId: string | null = null;
      if (input.id) {
        if (input.type === 'service') {
          const existingSvc = currentTaxonomy.services.find((s) => s.service_id === input.id);
          if (!existingSvc) {
            return NextResponse.json(
              { error: { code: 'NOT_FOUND', message: 'Service not found.', correlationId } },
              { status: 404 }
            );
          }
          existingCatId = existingSvc.category_id;
        } else {
          const existingSkill = currentTaxonomy.skills.find((sk) => sk.skill_id === input.id);
          if (!existingSkill) {
            return NextResponse.json(
              { error: { code: 'NOT_FOUND', message: 'Skill not found.', correlationId } },
              { status: 404 }
            );
          }
          existingCatId = existingSkill.category_id;
        }
      }
      const authoritativeCatId = existingCatId ?? input.categoryId ?? null;
      const authoritativeCat = authoritativeCatId
        ? currentTaxonomy.categories.find((c) => c.category_id === authoritativeCatId)
        : undefined;
      assertAuthorized(session, {
        permission: 'service.branch.manage',
        targetBranchId: authoritativeCat?.branch_id ?? null,
      });
      if (input.categoryId && input.categoryId !== authoritativeCatId) {
        const destCat = currentTaxonomy.categories.find((c) => c.category_id === input.categoryId);
        assertAuthorized(session, {
          permission: 'service.branch.manage',
          targetBranchId: destCat?.branch_id ?? null,
        });
      }
    } else {
      assertAuthorized(session, { permission: 'service.manage' });
    }

    if (input.basePrice !== undefined && input.type === 'service') {
      assertAuthorized(session, {
        permission: 'pricing.manage',
        requireStepUp: true,
      });
    }

    await repo.mutateServiceTaxonomy(input);

    await recordAdminAudit(repo, {
      userId: session.userId,
      action: `service.${input.type}.${input.action}`,
      entityType: input.type,
      entityId: input.id || input.name || null,
      details: input,
      ipAddress,
      correlationId,
    });

    const taxonomy = await repo.getServiceTaxonomy();
    return NextResponse.json({ taxonomy });
  });
}

