import { NextResponse } from 'next/server';
import { ServiceManageSchema } from '@/lib/contracts';
import { assertAuthorized, resolveAuthorizedBranchFilter } from '@/server/auth/rbac';
import { recordAdminAudit } from '@/server/audit/logger';
import { invalidatePublicLiveSnapshotCache } from '@/server/public/public-live-snapshot';
import type { ServiceTaxonomyItem } from '@/server/db/repository';
import { withAdminRoute } from '@/server/http/guard';

function scopeTaxonomy(
  taxonomy: ServiceTaxonomyItem,
  branchFilter: string[] | null
) {
  if (!branchFilter) return taxonomy;
  const categories = taxonomy.categories.filter(
    (category) => category.branch_id && branchFilter.includes(category.branch_id)
  );
  const categoryIds = new Set(categories.map((category) => category.category_id));
  const services = taxonomy.services.filter((service) => categoryIds.has(service.category_id));
  const serviceIds = new Set(services.map((service) => service.service_id));
  const skills = taxonomy.skills.filter(
    (skill) =>
      (skill.category_id && categoryIds.has(skill.category_id)) ||
      (skill.service_id && serviceIds.has(skill.service_id))
  );
  return { categories, services, skills };
}

export async function GET(req: Request) {
  return withAdminRoute(req, { permission: 'service.view' }, async ({ session, repo }) => {
    const url = new URL(req.url);
    const branchFilter = resolveAuthorizedBranchFilter(
      session,
      url.searchParams.get('branchId')
    );
    const taxonomy = await repo.getServiceTaxonomy();

    return NextResponse.json({ taxonomy: scopeTaxonomy(taxonomy, branchFilter) });
  });
}

export async function POST(req: Request) {
  return withAdminRoute(req, { permission: 'service.view' }, async ({ session, repo, correlationId, ipAddress }) => {
    const input = ServiceManageSchema.parse(await req.json());
    const currentTaxonomy = await repo.getServiceTaxonomy();
    const existingService = input.type === 'service' && input.id
      ? currentTaxonomy.services.find((service) => service.service_id === input.id)
      : undefined;

    if (input.type === 'service' && input.isPublished === true && input.publicationConfirmed !== true) {
      return NextResponse.json(
        { error: { code: 'PUBLICATION_CONFIRMATION_REQUIRED', message: 'Review the service details and confirm they are accurate before publishing.', correlationId } },
        { status: 422 }
      );
    }

    if (input.type === 'service' && input.isPublished === true) {
      const targetCategoryId = input.categoryId ?? existingService?.category_id;
      const category = currentTaxonomy.categories.find((item) => item.category_id === targetCategoryId);
      const description = input.description ?? existingService?.description ?? '';
      const price = input.basePrice ?? existingService?.base_price ?? 0;
      const priceWillBePublic = input.isPricePublic ?? existingService?.is_price_public ?? false;
      if (!category?.is_active || description.trim().length < 20) {
        return NextResponse.json(
          { error: { code: 'LISTING_INCOMPLETE', message: 'An active category and an accurate service description of at least 20 characters are required before publishing.', correlationId } },
          { status: 422 }
        );
      }
      if (priceWillBePublic && price <= 0) {
        return NextResponse.json(
          { error: { code: 'PUBLIC_PRICE_REQUIRED', message: 'Enter a verified price above zero or turn off public pricing before publishing.', correlationId } },
          { status: 422 }
        );
      }
    }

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

    const isPublishingAnApprovedPrice = input.type === 'service' && input.isPublished === true && !existingService?.is_published &&
      (input.isPricePublic ?? existingService?.is_price_public ?? false);
    // Saving the price a service already has is not a pricing change.
    const changesPrice = input.type === 'service' &&
      ((input.basePrice !== undefined && input.basePrice !== existingService?.base_price) ||
        (input.isPricePublic === true && !existingService?.is_price_public));
    if (changesPrice || isPublishingAnApprovedPrice) {
      assertAuthorized(session, {
        permission: 'pricing.manage',
        requireStepUp: true,
      });
    }

    await repo.mutateServiceTaxonomy(input);
    invalidatePublicLiveSnapshotCache();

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
    const branchFilter = resolveAuthorizedBranchFilter(session, null);
    return NextResponse.json({ taxonomy: scopeTaxonomy(taxonomy, branchFilter) });
  });
}

