import { revalidateTag, unstable_cache } from 'next/cache';
import type { AppReleaseChannel, AppReleasePlatform } from '@/lib/contracts';
import { getAdminRepository } from '@/server/db/store-factory';

async function loadPublicReleaseSnapshot(
  platform: AppReleasePlatform,
  channel: AppReleaseChannel
) {
  const repo = getAdminRepository();
  const [currentRelease, allChannelReleases] = await Promise.all([
    repo.getCurrentPublishedRelease({ platform, channel }),
    repo.listReleases({ platform, channel }),
  ]);

  return { currentRelease, allChannelReleases };
}

async function loadCurrentPublicRelease(
  platform: AppReleasePlatform,
  channel: AppReleaseChannel
) {
  const repo = getAdminRepository();
  return repo.getCurrentPublishedRelease({ platform, channel });
}

const getCachedPublicReleaseSnapshot = unstable_cache(
  loadPublicReleaseSnapshot,
  ['public-release-snapshot-v1'],
  { revalidate: 30, tags: ['public-release-snapshot'] }
);
const getCachedCurrentPublicRelease = unstable_cache(
  loadCurrentPublicRelease,
  ['public-current-release-v1'],
  { revalidate: 30, tags: ['public-release-snapshot'] }
);

export async function getCurrentPublicRelease(
  platform: AppReleasePlatform,
  channel: AppReleaseChannel
) {
  if (process.env.NODE_ENV === 'test') {
    return loadCurrentPublicRelease(platform, channel);
  }

  try {
    return await getCachedCurrentPublicRelease(platform, channel);
  } catch (error) {
    const message = error instanceof Error ? error.message : String(error);
    if (!message.toLowerCase().includes('static generation store')) {
      throw error;
    }

    return loadCurrentPublicRelease(platform, channel);
  }
}

export async function getPublicReleaseSnapshot(
  platform: AppReleasePlatform,
  channel: AppReleaseChannel
) {
  if (process.env.NODE_ENV === 'test') {
    return loadPublicReleaseSnapshot(platform, channel);
  }

  try {
    return await getCachedPublicReleaseSnapshot(platform, channel);
  } catch (error) {
    const message = error instanceof Error ? error.message : String(error);
    if (!message.toLowerCase().includes('static generation store')) {
      throw error;
    }

    // Keep repository-level tests and non-Next callers functional without a cache context.
    return loadPublicReleaseSnapshot(platform, channel);
  }
}

export function invalidatePublicReleaseSnapshotCache(): void {
  try {
    revalidateTag('public-release-snapshot');
  } catch (error) {
    console.warn(
      '[PublicReleaseSnapshot] cache invalidation failed:',
      error instanceof Error ? error.message : 'unknown error'
    );
  }
}
