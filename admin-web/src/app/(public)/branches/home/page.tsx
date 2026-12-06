import type { Metadata } from 'next';
import { BranchHomeScreen } from '@/features/public-website/screens/BranchHomeScreen';
import { getPublicLiveSnapshot } from '@/server/public/public-live-snapshot';

export const dynamic = 'force-dynamic';

export const metadata: Metadata = {
  title: 'SKAVIA Home — Residential Maintenance & Sanitary Engineering | SKAVIA',
  description:
    'Verified residential plumbing, concealed water leak detection, sanitary diagnostics, electrical short-circuit emergency care, and home carpentry with 4-digit arrival handshake OTP.',
};

export default async function BranchHomePage() {
  const snapshot = await getPublicLiveSnapshot();
  return <BranchHomeScreen services={snapshot.services} />;
}
