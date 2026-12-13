import type { Metadata } from 'next';
import { DownloadHubScreen } from '@/features/public-website/screens/DownloadHubScreen';
import { getPublicDistributionSnapshot } from '@/server/releases/distribution-snapshot';

export const revalidate = 30;

export const metadata: Metadata = {
  title: 'SKAVIA Android App — Download and Release Details | SKAVIA',
  description:
    'Check the currently published SKAVIA Android release, build information, supported device architecture, and available download.',
  alternates: {
    canonical: '/download',
  },
};

export default async function DownloadPage() {
  const initialDistribution = await getPublicDistributionSnapshot('');
  return <DownloadHubScreen initialDistribution={initialDistribution} />;
}
