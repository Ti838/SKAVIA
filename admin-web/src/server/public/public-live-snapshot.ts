import { createClient } from '@supabase/supabase-js';
import { getServerEnvConfig } from '@/server/config/env';
import {
  mapDbCatalogToPublicServices,
  type DbBranchRow,
  type DbCategoryRow,
  type DbServiceRow,
  type PublicServiceDetail,
} from '@/features/public-website/services-catalog-data';

export interface PublicLiveSnapshot {
  branches: DbBranchRow[];
  categories: DbCategoryRow[];
  services: PublicServiceDetail[];
  stats: {
    branchesCount: number;
    categoriesCount: number;
    servicesCount: number;
    totalSpecialistsCount: number;
    verifiedSpecialistsCount: number;
    completedJobsCount: number;
    openCareersCount: number;
    platformFeePercent: number;
    workerSharePercent: number;
  };
  supportEmail: string;
  supportHelplineConfigured: boolean;
  fetchedAt: string;
}

export const FALLBACK_PUBLIC_LIVE_SNAPSHOT: PublicLiveSnapshot = {
  branches: [],
  categories: [],
  services: [],
  stats: {
    branchesCount: 8,
    categoriesCount: 6,
    servicesCount: 0,
    totalSpecialistsCount: 0,
    verifiedSpecialistsCount: 0,
    completedJobsCount: 0,
    openCareersCount: 0,
    platformFeePercent: 15,
    workerSharePercent: 85,
  },
  supportEmail: 'timonbiswas33@gmail.com',
  supportHelplineConfigured: false,
  fetchedAt: new Date(0).toISOString(),
};

export async function getPublicLiveSnapshot(): Promise<PublicLiveSnapshot> {
  const fallbackSupportEmail =
    process.env.SKAVIA_SUPPORT_EMAIL?.trim() ||
    process.env.BREVO_FROM_EMAIL?.trim() ||
    'timonbiswas33@gmail.com';

  let cfg: ReturnType<typeof getServerEnvConfig> | null = null;
  try {
    cfg = getServerEnvConfig();
  } catch {
    cfg = null;
  }

  const supabaseUrl = cfg?.supabaseUrl || process.env.SUPABASE_URL?.trim() || '';
  const serviceRoleKey =
    cfg?.supabaseServiceRoleKey || process.env.SUPABASE_SERVICE_ROLE_KEY?.trim() || '';

  if (!supabaseUrl || !serviceRoleKey) {
    return {
      ...FALLBACK_PUBLIC_LIVE_SNAPSHOT,
      supportEmail: fallbackSupportEmail,
      fetchedAt: new Date().toISOString(),
    };
  }

  try {
    const supabase = createClient(supabaseUrl, serviceRoleKey, {
      auth: { persistSession: false },
    });

    const [
      branchesRes,
      categoriesRes,
      servicesRes,
      commissionRes,
      totalWorkersRes,
      verifiedWorkersRes,
      completedJobsRes,
      openCareersRes,
    ] = await Promise.all([
      supabase
        .from('branches')
        .select('branch_id, name, code, description, is_active')
        .eq('is_active', true)
        .order('name', { ascending: true }),
      supabase
        .from('categories')
        .select('category_id, branch_id, name, slug, icon_name, description, is_active')
        .eq('is_active', true)
        .order('name', { ascending: true }),
      supabase
        .from('services')
        .select('service_id, category_id, name, description, base_price')
        .order('name', { ascending: true }),
      supabase
        .from('commission_rules')
        .select('fee_percent')
        .eq('is_active', true)
        .is('branch_id', null)
        .is('category_id', null)
        .order('effective_from', { ascending: false })
        .limit(1)
        .maybeSingle(),
      supabase
        .from('worker_profiles')
        .select('worker_profile_id', { count: 'exact', head: true }),
      supabase
        .from('worker_profiles')
        .select('worker_profile_id', { count: 'exact', head: true })
        .eq('verification_status', 'Verified'),
      supabase
        .from('service_requests')
        .select('request_id', { count: 'exact', head: true })
        .eq('status', 'Completed'),
      supabase
        .from('job_postings')
        .select('posting_id', { count: 'exact', head: true })
        .eq('status', 'Published'),
    ]);

    const branches = (branchesRes.data ?? []) as DbBranchRow[];
    const categories = (categoriesRes.data ?? []) as DbCategoryRow[];
    const serviceRows = (servicesRes.data ?? []) as DbServiceRow[];
    const mappedServices = mapDbCatalogToPublicServices(branches, categories, serviceRows);

    const rawFee = Number(commissionRes.data?.fee_percent ?? 0.15);
    const normalizedFee =
      Number.isFinite(rawFee) && rawFee >= 0 && rawFee <= 0.5
        ? Math.round(rawFee * 100)
        : 15;

    return {
      branches,
      categories,
      services: mappedServices,
      stats: {
        branchesCount: branches.length || 8,
        categoriesCount: categories.length || 6,
        servicesCount: mappedServices.length,
        totalSpecialistsCount: totalWorkersRes.count ?? 0,
        verifiedSpecialistsCount: verifiedWorkersRes.count ?? 0,
        completedJobsCount: completedJobsRes.count ?? 0,
        openCareersCount: openCareersRes.count ?? 0,
        platformFeePercent: normalizedFee,
        workerSharePercent: 100 - normalizedFee,
      },
      supportEmail: fallbackSupportEmail,
      supportHelplineConfigured: Boolean(process.env.SKAVIA_SUPPORT_HELPLINE?.trim()),
      fetchedAt: new Date().toISOString(),
    };
  } catch {
    return {
      ...FALLBACK_PUBLIC_LIVE_SNAPSHOT,
      supportEmail: fallbackSupportEmail,
      fetchedAt: new Date().toISOString(),
    };
  }
}
