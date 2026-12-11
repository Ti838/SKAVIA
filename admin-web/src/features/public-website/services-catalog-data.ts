export interface PublicServiceDetail {
  slug: string;
  nameEn: string;
  nameBn: string;
  branchCode: string;
  branchNameEn: string;
  branchNameBn: string;
  categoryNameEn: string;
  categoryNameBn: string;
  priceRangeEn: string;
  priceRangeBn: string;
  basePriceBdt: number;
  isPricePublic: boolean;
  slaEn: string;
  slaBn: string;
  summaryEn: string;
  summaryBn: string;
  featuresEn: string[];
  featuresBn: string[];
  toolsEn: string[];
  toolsBn: string[];
  processStepsEn: Array<{ title: string; desc: string }>;
  processStepsBn: Array<{ title: string; desc: string }>;
  serviceNotesEn: string;
  serviceNotesBn: string;
}

export interface DbBranchRow {
  branch_id: string;
  name: string;
  code: string;
  description?: string | null;
  is_active?: boolean | null;
}

export interface DbCategoryRow {
  category_id: string;
  branch_id?: string | null;
  name: string;
  slug: string;
  icon_name?: string | null;
  description?: string | null;
  is_active?: boolean | null;
}

export interface DbServiceRow {
  service_id: string;
  category_id: string;
  name: string;
  description?: string | null;
  base_price?: number | string | null;
  is_price_public?: boolean | null;
}

export function slugifyServiceName(name: string): string {
  return name
    .toLowerCase()
    .replace(/&/g, 'and')
    .replace(/[^a-z0-9]+/g, '-')
    .replace(/^-+|-+$/g, '');
}

function normalizeBranchCode(rawCode?: string | null): string {
  return String(rawCode || '').trim().toUpperCase();
}

export function mapDbCatalogToPublicServices(
  branches: DbBranchRow[],
  categories: DbCategoryRow[],
  services: DbServiceRow[]
): PublicServiceDetail[] {
  const branchById = new Map(branches.map((b) => [b.branch_id, b]));
  const categoryById = new Map(categories.map((c) => [c.category_id, c]));

  return services.flatMap((svc) => {
    const category = categoryById.get(svc.category_id);
    const branch = category?.branch_id ? branchById.get(category.branch_id) : undefined;
    if (!category || !branch) return [];
    const branchCode = normalizeBranchCode(branch?.code);
    if (!branchCode) return [];
    const branchNameEn = branch.name;
    const categoryNameEn = category.name;
    const isPricePublic = svc.is_price_public === true;
    const numericPrice = isPricePublic ? Number(svc.base_price ?? 0) : 0;
    const basePriceBdt = Number.isFinite(numericPrice) && numericPrice > 0 ? numericPrice : 0;
    const formattedPrice = basePriceBdt > 0
      ? `৳ ${basePriceBdt.toLocaleString('en-US')}`
      : 'Quote required';

    const priceRangeEn = formattedPrice;
    const priceRangeBn = basePriceBdt > 0 ? formattedPrice : 'কোট প্রয়োজন';
    const summaryEn = svc.description?.trim();
    if (!summaryEn || summaryEn.length < 20) return [];

    return [{
      slug: slugifyServiceName(svc.name) || svc.service_id,
      nameEn: svc.name,
      nameBn: svc.name,
      branchCode,
      branchNameEn,
      branchNameBn: branchNameEn,
      categoryNameEn,
      categoryNameBn: categoryNameEn,
      priceRangeEn,
      priceRangeBn,
      basePriceBdt,
      isPricePublic: isPricePublic && basePriceBdt > 0,
      slaEn: 'Confirm availability',
      slaBn: 'প্রাপ্যতা নিশ্চিত করুন',
      summaryEn,
      summaryBn: summaryEn,
      featuresEn: [],
      featuresBn: [],
      toolsEn: [],
      toolsBn: [],
      processStepsEn: [],
      processStepsBn: [],
      serviceNotesEn:
        'This catalog describes available service information. Confirm the final scope, availability, price, payment and applicable terms before accepting a booking.',
      serviceNotesBn:
        'এই ক্যাটালগে সার্ভিসের তথ্য দেখানো হয়। বুকিং গ্রহণের আগে কাজের পরিধি, প্রাপ্যতা, মূল্য, পেমেন্ট ও প্রযোজ্য শর্ত নিশ্চিত করুন।',
    }];
  });
}

// Preserved empty static constant for compatibility; live catalog rows are hydrated from Supabase via getPublicLiveSnapshot().
export const PUBLIC_SERVICES: PublicServiceDetail[] = [];
