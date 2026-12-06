import type { Metadata } from 'next';
import { notFound } from 'next/navigation';
import { ServiceDetailScreen } from '@/features/public-website/screens/ServiceDetailScreen';
import { getPublicLiveSnapshot } from '@/server/public/public-live-snapshot';

export const dynamic = 'force-dynamic';

interface Props {
  params: Promise<{ slug: string }>;
}

export async function generateMetadata({ params }: Props): Promise<Metadata> {
  const { slug } = await params;
  const snapshot = await getPublicLiveSnapshot();
  const service = snapshot.services.find((s) => s.slug === slug);
  if (!service) return { title: 'Service Not Found | SKAVIA' };

  return {
    title: `${service.nameEn} — ${service.branchNameEn} | SKAVIA`,
    description: service.summaryEn,
  };
}

export default async function ServiceDetailPage({ params }: Props) {
  const { slug } = await params;
  const snapshot = await getPublicLiveSnapshot();
  const service = snapshot.services.find((s) => s.slug === slug);
  if (!service) {
    notFound();
  }

  return <ServiceDetailScreen service={service} />;
}
