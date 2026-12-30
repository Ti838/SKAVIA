import { createClient } from '@supabase/supabase-js';
import { revalidateTag, unstable_cache } from 'next/cache';
import { getServerEnvConfig } from '@/server/config/env';
import { SKAVIA_SUPPORT_PHONE_DISPLAY } from '@/lib/public-contact';
import {
  mapDbCatalogToPublicServices,
  type DbBranchRow,
  type DbCategoryRow,
  type DbServiceRow,
  type PublicServiceDetail,
} from '@/features/public-website/data/services-catalog-data';
import { DEFAULT_PLATFORM_FEE } from '@/lib/commission';
import { REAL_SPECIALIST_FILTER } from '@/lib/worker-placeholder';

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
  supportEmail: string | null;
  supportHelpline: string;
  fetchedAt: string;
}

export const FALLBACK_PUBLIC_LIVE_SNAPSHOT: PublicLiveSnapshot = {
  branches: [],
  categories: [],
  services: [],
  stats: {
    branchesCount: 0,
    categoriesCount: 0,
    servicesCount: 0,
    totalSpecialistsCount: 0,
    verifiedSpecialistsCount: 0,
    completedJobsCount: 0,
    openCareersCount: 0,
    platformFeePercent: 15,
    workerSharePercent: 85,
  },
  supportEmail: null,
  supportHelpline: SKAVIA_SUPPORT_PHONE_DISPLAY,
  fetchedAt: new Date(0).toISOString(),
};

async function loadPublicLiveSnapshot(): Promise<PublicLiveSnapshot> {
  const configuredSupportEmail = process.env.SKAVIA_SUPPORT_EMAIL?.trim() || null;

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
      supportEmail: configuredSupportEmail,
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
        .select('service_id, category_id, name, description, base_price, is_price_public')
        .eq('is_published', true)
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
        .select('worker_profile_id', { count: 'exact', head: true })
        .or(REAL_SPECIALIST_FILTER),
      supabase
        .from('worker_profiles')
        .select('worker_profile_id', { count: 'exact', head: true })
        .eq('verification_status', 'Verified')
        .or(REAL_SPECIALIST_FILTER),
      supabase
        .from('service_requests')
        .select('service_request_id', { count: 'exact', head: true })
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

    const rawFee = Number(commissionRes.data?.fee_percent ?? DEFAULT_PLATFORM_FEE);
    const normalizedFee =
      Number.isFinite(rawFee) && rawFee >= 0 && rawFee <= 0.5
        ? Math.round(rawFee * 100)
        : 15;

    return {
      branches,
      categories,
      services: mappedServices,
      stats: {
        branchesCount: branches.length,
        categoriesCount: categories.length,
        servicesCount: mappedServices.length,
        totalSpecialistsCount: totalWorkersRes.count ?? 0,
        verifiedSpecialistsCount: verifiedWorkersRes.count ?? 0,
        completedJobsCount: completedJobsRes.count ?? 0,
        openCareersCount: openCareersRes.count ?? 0,
        platformFeePercent: normalizedFee,
        workerSharePercent: 100 - normalizedFee,
      },
      supportEmail: configuredSupportEmail,
      supportHelpline: SKAVIA_SUPPORT_PHONE_DISPLAY,
      fetchedAt: new Date().toISOString(),
    };
  } catch {
    return {
      ...FALLBACK_PUBLIC_LIVE_SNAPSHOT,
      supportEmail: configuredSupportEmail,
      fetchedAt: new Date().toISOString(),
    };
  }
}

const getCachedPublicLiveSnapshot = unstable_cache(
  loadPublicLiveSnapshot,
  ['public-live-snapshot-v1'],
  { revalidate: 30, tags: ['public-live-snapshot'] }
);

export async function getPublicLiveSnapshot(): Promise<PublicLiveSnapshot> {
  try {
    return await getCachedPublicLiveSnapshot();
  } catch {
    return {
      ...FALLBACK_PUBLIC_LIVE_SNAPSHOT,
      supportEmail: process.env.SKAVIA_SUPPORT_EMAIL?.trim() || null,
      fetchedAt: new Date().toISOString(),
    };
  }
}

export function invalidatePublicLiveSnapshotCache(): void {
  try {
    revalidateTag('public-live-snapshot');
  } catch (error) {
    console.warn(
      '[PublicLiveSnapshot] cache invalidation failed:',
      error instanceof Error ? error.message : 'unknown error'
    );
  }
}
