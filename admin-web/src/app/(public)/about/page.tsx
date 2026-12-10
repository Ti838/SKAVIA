import type { Metadata } from 'next';
import { AboutScreen } from '@/features/public-website/screens/AboutScreen';
import { getPublicLiveSnapshot } from '@/server/public/public-live-snapshot';

export const dynamic = 'force-dynamic';

export const metadata: Metadata = {
  title: 'About SKAVIA — Accountable Service & Workforce Enterprise in Bangladesh',
  description: 'Learn about SKAVIA services, currently available branches, and the booking workflow.',
};

export default async function AboutPage() {
  const snapshot = await getPublicLiveSnapshot();
  return <AboutScreen liveBranches={snapshot.branches} />;
}
