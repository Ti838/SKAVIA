import { describe, expect, it } from 'vitest';
import {
  mapDbCatalogToPublicServices,
  slugifyServiceName,
} from '@/features/public-website/data/services-catalog-data';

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
          description: 'Deep coil wash and refrigerant pressure audit, with scope reviewed before a service request is accepted.',
          base_price: 1800,
          is_price_public: true,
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
      priceRangeEn: '৳ 1,800',
    });
  });

  it('masks a stored price until it is explicitly approved for public display', () => {
    const mapped = mapDbCatalogToPublicServices(
      [{ branch_id: 'b1', name: 'SKAVIA Technical', code: 'TECH', is_active: true }],
      [{ category_id: 'c1', branch_id: 'b1', name: 'Electrical', slug: 'electrical', is_active: true }],
      [{
        service_id: 's1',
        category_id: 'c1',
        name: 'Panel Inspection',
        description: 'Inspection scope and the final quote are confirmed for each request.',
        base_price: 5500,
        is_price_public: false,
      }]
    );

    expect(mapped).toHaveLength(1);
    expect(mapped[0]).toMatchObject({
      basePriceBdt: 0,
      isPricePublic: false,
      priceRangeEn: 'Quote required',
      featuresEn: [],
      processStepsEn: [],
    });
  });

  it('does not create catalog copy when the database description is empty', () => {
    const mapped = mapDbCatalogToPublicServices(
      [{ branch_id: 'b1', name: 'SKAVIA Technical', code: 'TECH', is_active: true }],
      [{ category_id: 'c1', branch_id: 'b1', name: 'Electrical', slug: 'electrical', is_active: true }],
      [{ service_id: 's1', category_id: 'c1', name: 'Panel Inspection', description: '', base_price: 0 }]
    );

    expect(mapped).toEqual([]);
  });
});
