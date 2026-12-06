import type { Metadata } from 'next';
import { ServicesCatalogScreen } from '@/features/public-website/screens/ServicesCatalogScreen';
import { getPublicLiveSnapshot } from '@/server/public/public-live-snapshot';

export const dynamic = 'force-dynamic';

export const metadata: Metadata = {
  title: 'Services Directory — Transparent Trade Solutions & Pricing | SKAVIA',
  description:
    'Browse SKAVIA’s live catalog of accountable trade services across residential maintenance, HVAC, electrical, plumbing, IT security, and commercial renovations with transparent BDT pricing and 4-digit arrival OTP.',
};

export default async function ServicesCatalogPage() {
  const snapshot = await getPublicLiveSnapshot();
  return <ServicesCatalogScreen services={snapshot.services} />;
}
