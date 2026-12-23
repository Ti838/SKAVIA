import type { Metadata } from 'next';
import { PricingScreen } from '@/features/public-website/screens/PricingScreen';
import { getPublicLiveSnapshot } from '@/server/public/public-live-snapshot';

export const revalidate = 30;

export const metadata: Metadata = {
  title: 'Pricing & Platform Fees (85/15 Transparent Split)',
  description:
    'SKAVIA operates on a transparent 15% platform fee, 85% specialist pool, and 0% client surcharge model with server-verified escrow.',
  alternates: {
    canonical: 'https://skavia-bd.vercel.app/pricing',
  },
};

export default async function PricingPage() {
  const snapshot = await getPublicLiveSnapshot();
  return (
    <PricingScreen
      platformFeePercent={snapshot.stats.platformFeePercent}
      workerSharePercent={snapshot.stats.workerSharePercent}
    />
  );
}
