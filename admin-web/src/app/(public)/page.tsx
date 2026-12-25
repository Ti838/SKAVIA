import { PublicWebsiteScreen } from '@/features/public-website/screens/PublicWebsiteScreen';
import { getPublicLiveSnapshot } from '@/server/public/public-live-snapshot';

export const revalidate = 30;

export default async function PublicHomePage() {
  return <PublicWebsiteScreen liveSnapshot={await getPublicLiveSnapshot()} />;
}
