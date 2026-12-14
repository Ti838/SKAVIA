import type { Metadata } from 'next';
import { DownloadHubScreen } from '@/features/public-website/screens/DownloadHubScreen';
import { getPublicDistributionSnapshot } from '@/server/releases/distribution-snapshot';

export const revalidate = 30;

export const metadata: Metadata = {
  title: 'Download SKAVIA App — Android, Windows & Linux Releases | SKAVIA',
  description:
    'Automatic system detection for SKAVIA releases across Android APK, Windows x64 Desktop, Linux x64 Desktop, and Apple platform status.',
  alternates: {
    canonical: '/download',
  },
};

export default async function DownloadPage() {
  const initialDistribution = await getPublicDistributionSnapshot('');
  return <DownloadHubScreen initialDistribution={initialDistribution} />;
}
