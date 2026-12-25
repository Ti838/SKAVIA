import type { Metadata } from 'next';
import { BranchesOverviewScreen } from '@/features/public-website/screens/BranchesOverviewScreen';
import { getPublicLiveSnapshot } from '@/server/public/public-live-snapshot';

export const revalidate = 30;

export const metadata: Metadata = {
  title: 'Branches | SKAVIA',
  description:
    'Eight SKAVIA branches for home, technical, construction, business and other skilled work.',
};

export default async function PublicBranchesPage() {
  const snapshot = await getPublicLiveSnapshot();
  return (
    <BranchesOverviewScreen
      liveBranches={snapshot.branches}
    />
  );
}
