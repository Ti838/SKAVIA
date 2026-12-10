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
      `${svc.name} is listed in the SKAVIA service catalog. Confirm the booking scope and final terms before work begins.`;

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
      slaEn: 'Confirm availability',
      slaBn: 'প্রাপ্যতা নিশ্চিত করুন',
      summaryEn,
      summaryBn: summaryEn,
      featuresEn: [
        'Service request and assignment status where supported',
        'Arrival or completion confirmation flow where supported',
        'Payment and refund status recorded according to the selected method',
      ],
      featuresBn: [
        'সমর্থিত ক্ষেত্রে সার্ভিস রিকোয়েস্ট ও অ্যাসাইনমেন্ট স্ট্যাটাস',
        'সমর্থিত ক্ষেত্রে আগমন বা কাজ সম্পন্নের কনফার্মেশন',
        'নির্বাচিত পদ্ধতি অনুযায়ী পেমেন্ট ও রিফান্ড স্ট্যাটাস',
      ],
      toolsEn: [
        'Booking status records',
        'Arrival/completion confirmation where supported',
        'Payment receipt where issued',
      ],
      toolsBn: [
        'বুকিং স্ট্যাটাস রেকর্ড',
        'সমর্থিত ক্ষেত্রে আগমন/সমাপ্তির কনফার্মেশন',
        'ইস্যু হলে পেমেন্ট রসিদ',
      ],
      processStepsEn: [
        {
          title: 'Submit Request in SKAVIA App',
          desc: 'Describe the service need and review the catalog information and available price.',
        },
        {
          title: 'Specialist assignment',
          desc: 'Assignment depends on service availability and the recorded booking status.',
        },
        {
          title: '4-Digit Arrival Handshake OTP',
          desc: 'Use the in-app confirmation flow when it is provided for the booking.',
        },
        {
          title: 'Completion & payment record',
          desc: 'Review the completion and payment status shown for the booking. Tax documents are issued only when applicable.',
        },
      ],
      processStepsBn: [
        {
          title: 'SKAVIA অ্যাপে রিকোয়েস্ট দিন',
          desc: 'সমস্যার বিবরণ লিখুন অথবা SKAVIA AI দিয়ে প্রয়োজনীয়তা যাচাই করুন।',
        },
        {
          title: 'কর্মী অ্যাসাইনমেন্ট',
          desc: 'সার্ভিসের প্রাপ্যতা ও বুকিং স্ট্যাটাস অনুযায়ী অ্যাসাইনমেন্ট হবে।',
        },
        {
          title: '৪-সংখ্যার আগমন ওটিপি',
          desc: 'বুকিংয়ে অ্যাপের কনফার্মেশন থাকলে সেটি ব্যবহার করুন।',
        },
        {
          title: 'কাজ সম্পন্ন ও পেমেন্ট রেকর্ড',
          desc: 'বুকিংয়ে দেখানো কাজের সমাপ্তি ও পেমেন্ট স্ট্যাটাস দেখুন। প্রযোজ্য হলে করের নথি দেওয়া হয়।',
        },
      ],
      serviceNotesEn:
        'This catalog describes available service information. Confirm the final scope, availability, price, payment and applicable terms before accepting a booking.',
      serviceNotesBn:
        'এই ক্যাটালগে সার্ভিসের তথ্য দেখানো হয়। বুকিং গ্রহণের আগে কাজের পরিধি, প্রাপ্যতা, মূল্য, পেমেন্ট ও প্রযোজ্য শর্ত নিশ্চিত করুন।',
    }];
  });
}

// Preserved empty static constant for compatibility; live catalog rows are hydrated from Supabase via getPublicLiveSnapshot().
export const PUBLIC_SERVICES: PublicServiceDetail[] = [];
