import type { Metadata } from 'next';
import { headers } from 'next/headers';
import { DownloadHubScreen } from '@/features/public-website/screens/DownloadHubScreen';
import { resolveHeaderOrigin } from '@/server/http/origin';
import { getPublicDistributionSnapshot } from '@/server/releases/distribution-snapshot';

export const dynamic = 'force-dynamic';

export const metadata: Metadata = {
  title: 'SKAVIA Android App — Download and Release Details | SKAVIA',
  description:
    'Check the currently published SKAVIA Android release, build information, supported device architecture, and available download.',
};

export default async function DownloadPage() {
  const reqHeaders = await headers();
  const origin = resolveHeaderOrigin(reqHeaders);
  const initialDistribution = await getPublicDistributionSnapshot(origin);
  return <DownloadHubScreen initialDistribution={initialDistribution} />;
}
