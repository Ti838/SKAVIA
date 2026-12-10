import type { Metadata } from 'next';
import { ServicesCatalogScreen } from '@/features/public-website/screens/ServicesCatalogScreen';
import { getPublicLiveSnapshot } from '@/server/public/public-live-snapshot';

export const dynamic = 'force-dynamic';

export const metadata: Metadata = {
  title: 'Services Directory — Transparent Trade Solutions & Pricing | SKAVIA',
  description:
    'Browse the current SKAVIA service catalog and review available service descriptions, prices, and booking details.',
};

export default async function ServicesCatalogPage() {
  const snapshot = await getPublicLiveSnapshot();
  return <ServicesCatalogScreen services={snapshot.services} />;
}
