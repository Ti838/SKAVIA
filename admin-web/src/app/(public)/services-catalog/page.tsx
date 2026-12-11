import type { Metadata } from 'next';
import { ServicesCatalogScreen } from '@/features/public-website/screens/ServicesCatalogScreen';
import { getPublicLiveSnapshot } from '@/server/public/public-live-snapshot';

export const dynamic = 'force-dynamic';

export const metadata: Metadata = {
  title: 'Published Services | SKAVIA',
  description:
    'Browse current SKAVIA service listings. Prices are shown only when approved for public display.',
};

export default async function ServicesCatalogPage() {
  const snapshot = await getPublicLiveSnapshot();
  return <ServicesCatalogScreen services={snapshot.services} />;
}
