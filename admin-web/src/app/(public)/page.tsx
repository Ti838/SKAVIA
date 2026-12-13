import { PublicWebsiteScreen } from '@/features/public-website/screens/PublicWebsiteScreen';
import { getPublicLiveSnapshot } from '@/server/public/public-live-snapshot';
import { getPublicDistributionSnapshot } from '@/server/releases/distribution-snapshot';

export const revalidate = 30;

export default async function PublicHomePage() {
  const [initialDistribution, liveSnapshot] = await Promise.all([
    getPublicDistributionSnapshot(''),
    getPublicLiveSnapshot(),
  ]);
  return (
    <PublicWebsiteScreen
      initialDistribution={initialDistribution}
      liveSnapshot={liveSnapshot}
    />
  );
}
