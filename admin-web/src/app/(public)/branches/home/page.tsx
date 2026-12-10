import type { Metadata } from 'next';
import { BranchHomeScreen } from '@/features/public-website/screens/BranchHomeScreen';
import { getPublicLiveSnapshot } from '@/server/public/public-live-snapshot';

export const dynamic = 'force-dynamic';

export const metadata: Metadata = {
  title: 'SKAVIA Home — Residential Maintenance & Sanitary Engineering | SKAVIA',
  description:
    'Browse currently published residential repair and maintenance services, review booking details, and contact SKAVIA support.',
};

export default async function BranchHomePage() {
  const snapshot = await getPublicLiveSnapshot();
  return <BranchHomeScreen services={snapshot.services} />;
}
