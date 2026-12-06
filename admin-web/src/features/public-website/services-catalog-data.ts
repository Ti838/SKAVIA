export interface PublicServiceDetail {
  slug: string;
  nameEn: string;
  nameBn: string;
  branchCode: 'HOME' | 'TECH' | 'AGRI' | 'LOGI' | 'DIGI' | 'BIZ' | 'CONS' | 'EVNT';
  branchNameEn: string;
  branchNameBn: string;
  categoryNameEn: string;
  categoryNameBn: string;
  priceRangeEn: string;
  priceRangeBn: string;
  basePriceBdt: number;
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
  safetyGuaranteeEn: string;
  safetyGuaranteeBn: string;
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
}

const VALID_BRANCH_CODES = new Set([
  'HOME',
  'TECH',
  'AGRI',
  'LOGI',
  'DIGI',
  'BIZ',
  'CONS',
  'EVNT',
]);

export function slugifyServiceName(name: string): string {
  return name
    .toLowerCase()
    .replace(/&/g, 'and')
    .replace(/[^a-z0-9]+/g, '-')
    .replace(/^-+|-+$/g, '');
}

function normalizeBranchCode(rawCode?: string | null): PublicServiceDetail['branchCode'] {
  const upper = String(rawCode || '').trim().toUpperCase();
  if (VALID_BRANCH_CODES.has(upper)) {
    return upper as PublicServiceDetail['branchCode'];
  }
  return 'TECH';
}

export function mapDbCatalogToPublicServices(
  branches: DbBranchRow[],
  categories: DbCategoryRow[],
  services: DbServiceRow[]
): PublicServiceDetail[] {
  const branchById = new Map(branches.map((b) => [b.branch_id, b]));
  const categoryById = new Map(categories.map((c) => [c.category_id, c]));

  return services.map((svc) => {
    const category = categoryById.get(svc.category_id);
    const branch = category?.branch_id ? branchById.get(category.branch_id) : undefined;
    const branchCode = normalizeBranchCode(branch?.code);
    const branchNameEn = branch?.name || `SKAVIA ${branchCode}`;
    const categoryNameEn = category?.name || 'Verified Trade Service';
    const numericPrice = Number(svc.base_price ?? 0);
    const basePriceBdt = Number.isFinite(numericPrice) && numericPrice > 0 ? numericPrice : 0;
    const formattedPrice = basePriceBdt > 0
      ? `৳ ${basePriceBdt.toLocaleString('en-US')}`
      : 'Custom Quote';

    const priceRangeEn = basePriceBdt > 0 ? `From ${formattedPrice}` : 'Custom Quote';
    const priceRangeBn = basePriceBdt > 0 ? `${formattedPrice} থেকে` : 'কাস্টম কোট';
    const summaryEn =
      svc.description?.trim() ||
      category?.description?.trim() ||
      `${svc.name} executed by NID-verified SKAVIA technicians with arrival OTP protection.`;

    return {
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
      slaEn: 'Scheduled / Dispatch',
      slaBn: 'নির্ধারিত / ডিসপ্যাচ',
      summaryEn,
      summaryBn: summaryEn,
      featuresEn: [
        '4-digit physical arrival OTP verification before work starts',
        'Protected escrow payment held until completion sign-off',
        `Managed directly under ${branchNameEn} quality oversight`,
      ],
      featuresBn: [
        'কাজ শুরুর আগে ৪-ডিজিট আগমন ওটিপি যাচাই',
        'কাজ সম্পন্ন নিশ্চিত হওয়া পর্যন্ত নিরাপদ এস্ক্রো পেমেন্ট',
        `${branchNameEn}-এর তত্ত্বাবধানে মানসম্মত সেবা`,
      ],
      toolsEn: [
        'NID-verified specialist kit',
        'Digital job completion log & OTP',
        'SSLCommerz / SKAVIA Escrow Receipt',
      ],
      toolsBn: [
        'এনআইডি যাচাইকৃত টেকনিশিয়ান টুলকিট',
        'ডিজিটাল জব কমপ্লিশন ওটিপি লগ',
        'SSLCommerz / SKAVIA এস্ক্রো রসিদ',
      ],
      processStepsEn: [
        {
          title: 'Submit Request in SKAVIA App',
          desc: 'Describe your scope or let SKAVIA AI diagnose requirements & transparent base rate.',
        },
        {
          title: 'Verified Specialist Assignment',
          desc: 'An NID-verified specialist from the assigned branch accepts your request.',
        },
        {
          title: '4-Digit Arrival Handshake OTP',
          desc: 'Share your 4-digit OTP only after confirming the specialist arrives on site.',
        },
        {
          title: 'Inspection & Escrow Release',
          desc: 'Verify completion cleanly and receive your official VAT & escrow receipt.',
        },
      ],
      processStepsBn: [
        {
          title: 'SKAVIA অ্যাপে রিকোয়েস্ট দিন',
          desc: 'সমস্যার বিবরণ লিখুন অথবা SKAVIA AI দিয়ে প্রয়োজনীয়তা যাচাই করুন।',
        },
        {
          title: 'ভেরিফায়েড কর্মী বরাদ্দ',
          desc: 'সংশ্লিষ্ট শাখার এনআইডি-ভেরিফায়েড টেকনিশিয়ান আপনার কাজ গ্রহণ করবেন।',
        },
        {
          title: '৪-সংখ্যার আগমন ওটিপি',
          desc: 'কর্মী আপনার ঠিকানায় পৌঁছানোর পর অ্যাপের ৪-সংখ্যার ওটিপি প্রদান করুন।',
        },
        {
          title: 'কাজ যাচাই ও পেমেন্ট সম্পন্ন',
          desc: 'কাজ সন্তোষজনকভাবে শেষ হলে এস্ক্রো রিলিজ ও অফিসিয়াল রসিদ পান।',
        },
      ],
      safetyGuaranteeEn:
        'Protected by SKAVIA NID verification, 4-digit on-site handshake OTP, and 85/15 escrow accountability.',
      safetyGuaranteeBn:
        'SKAVIA এনআইডি ভেরিফিকেশন, ৪-ডিজিট আগমন ওটিপি এবং ৮৫/১৫ এস্ক্রো সুরক্ষার আওতাভুক্ত।',
    };
  });
}

// Preserved empty static constant for compatibility; live catalog rows are hydrated from Supabase via getPublicLiveSnapshot().
export const PUBLIC_SERVICES: PublicServiceDetail[] = [];
