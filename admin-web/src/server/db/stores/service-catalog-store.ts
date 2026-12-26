import type { ServiceTaxonomyItem } from '../repository';
import { firstJoined, type StoreDbClient } from './base';

/** Categories, services and skills customers can choose from. */
export class ServiceCatalogStore {
  constructor(private readonly db: StoreDbClient) {}

  async getServiceTaxonomy(): Promise<ServiceTaxonomyItem> {
    const [cats, svcs, sks] = await Promise.all([
      this.db
        .from('categories')
        .select('category_id, branch_id, name, slug, icon_name, is_active, branches(name)')
        .order('name'),
      this.db
        .from('services')
        .select('service_id, category_id, name, description, base_price, is_published, is_price_public')
        .order('name'),
      this.db.from('skills').select('skill_id, category_id, service_id, name').order('name'),
    ]);

    return {
      categories: (cats.data ?? []).map((c) => {
        const b = firstJoined(c.branches);
        return {
          category_id: c.category_id,
          branch_id: c.branch_id ?? null,
          branch_name: b?.name ?? null,
          name: c.name,
          slug: c.slug,
          icon_name: c.icon_name,
          is_active: Boolean(c.is_active),
        };
      }),
      services: (svcs.data ?? []).map((s) => ({
        service_id: s.service_id,
        category_id: s.category_id,
        name: s.name,
        description: s.description ?? null,
        base_price: Number(s.base_price ?? 0),
        is_published: Boolean(s.is_published),
        is_price_public: Boolean(s.is_price_public),
      })),
      skills: (sks.data ?? []).map((k) => ({
        skill_id: k.skill_id,
        category_id: k.category_id ?? null,
        service_id: k.service_id ?? null,
        name: k.name,
      })),
    };
  }

  async mutateServiceTaxonomy(input: Record<string, unknown>): Promise<void> {
    const type = input.type as string;
    const action = input.action as string;

    if (type === 'category') {
      if (action === 'create') {
        const { error } = await this.db.from('categories').insert({
          branch_id: input.branchId ?? null,
          name: input.name,
          slug: input.slug,
          icon_name: input.iconName ?? 'build',
          description: input.description ?? null,
          is_active: true,
        });
        if (error) throw new Error(error.message);
      } else if (action === 'toggle' && input.id) {
        const { error } = await this.db
          .from('categories')
          .update({ is_active: Boolean(input.isActive) })
          .eq('category_id', input.id);
        if (error) throw new Error(error.message);
      } else if (action === 'update' && input.id) {
        const { error } = await this.db
          .from('categories')
          .update({
            name: input.name,
            description: input.description,
            branch_id: input.branchId,
          })
          .eq('category_id', input.id);
        if (error) throw new Error(error.message);
      }
    } else if (type === 'service') {
      if (action === 'create') {
        const { error } = await this.db.from('services').insert({
          category_id: input.categoryId,
          name: input.name,
          description: input.description ?? null,
          base_price: input.basePrice ?? 0,
          is_published: Boolean(input.isPublished),
          is_price_public: Boolean(input.isPricePublic),
        });
        if (error) throw new Error(error.message);
      } else if (action === 'update' && input.id) {
        const changes: Record<string, unknown> = {
          name: input.name,
          description: input.description,
        };
        if (input.basePrice !== undefined) changes.base_price = input.basePrice;
        if (input.isPricePublic !== undefined) changes.is_price_public = input.isPricePublic;
        const { error } = await this.db
          .from('services')
          .update(changes)
          .eq('service_id', input.id);
        if (error) throw new Error(error.message);
      } else if (action === 'toggle' && input.id) {
        const { error } = await this.db
          .from('services')
          .update({ is_published: Boolean(input.isPublished) })
          .eq('service_id', input.id);
        if (error) throw new Error(error.message);
      }
    } else if (type === 'skill' && action === 'create') {
      const { error } = await this.db.from('skills').insert({
        category_id: input.categoryId ?? null,
        name: input.name,
        description: input.description ?? null,
      });
      if (error) throw new Error(error.message);
    }
  }
}
