import type { Metadata } from 'next';
import { BranchesOverviewScreen } from '@/features/public-website/screens/BranchesOverviewScreen';
import { getPublicLiveSnapshot } from '@/server/public/public-live-snapshot';

export const revalidate = 30;

export const metadata: Metadata = {
  title: 'SKAVIA Branches — SKAVIA Home, Technical & Active Divisions | SKAVIA',
  description:
    'Explore SKAVIA Home, SKAVIA Technical, and all officially configured active specialization branches.',
};

export default async function PublicBranchesPage() {
  const snapshot = await getPublicLiveSnapshot();
  return (
    <BranchesOverviewScreen
      liveBranches={snapshot.branches}
      liveServices={snapshot.services}
    />
  );
}
