import { describe, expect, it } from 'vitest';
import {
  mapDbCatalogToPublicServices,
  slugifyServiceName,
} from '@/features/public-website/services-catalog-data';

describe('Public live service catalog mapper', () => {
  it('slugifies service names deterministically', () => {
    expect(slugifyServiceName('DB Board Balancing & Breaker Upgrade')).toBe(
      'db-board-balancing-and-breaker-upgrade'
    );
  });

  it('maps live Supabase branches, categories, and services into PublicServiceDetail', () => {
    const mapped = mapDbCatalogToPublicServices(
      [
        { branch_id: 'b1', name: 'SKAVIA Technical', code: 'TECH', is_active: true },
        { branch_id: 'b2', name: 'SKAVIA Home', code: 'HOME', is_active: true },
      ],
      [
        {
          category_id: 'c1',
          branch_id: 'b1',
          name: 'HVAC & Cooling Systems',
          slug: 'ac-cooling',
          is_active: true,
        },
      ],
      [
        {
          service_id: 's1',
          category_id: 'c1',
          name: 'Inverter AC Master Servicing',
          description: 'Deep coil wash and refrigerant pressure audit.',
          base_price: 1800,
        },
      ]
    );

    expect(mapped).toHaveLength(1);
    expect(mapped[0]).toMatchObject({
      slug: 'inverter-ac-master-servicing',
      branchCode: 'TECH',
      branchNameEn: 'SKAVIA Technical',
      categoryNameEn: 'HVAC & Cooling Systems',
      basePriceBdt: 1800,
      priceRangeEn: 'From ৳ 1,800',
    });
  });
});
