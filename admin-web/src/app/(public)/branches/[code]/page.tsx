import type { Metadata } from 'next';
import { notFound, redirect } from 'next/navigation';
import { BRANCH_LANDING_MAP } from '@/features/public-website/data/branch-landing-data';
import { BranchDetailScreen } from '@/features/public-website/screens/BranchDetailScreen';
import { getPublicLiveSnapshot } from '@/server/public/public-live-snapshot';

export const revalidate = 30;

export function generateStaticParams() {
  return Object.keys(BRANCH_LANDING_MAP).map((code) => ({ code }));
}

export async function generateMetadata({
  params,
}: {
  params: Promise<{ code: string }>;
}): Promise<Metadata> {
  const { code } = await params;
  const slug = code.trim().toLowerCase();
  const branch = BRANCH_LANDING_MAP[slug];

  if (!branch) {
    return { title: 'SKAVIA Branch' };
  }

  return {
    title: `${branch.name} — ${branch.headlineAccent.replace(/\.$/, '')}`,
    description: branch.summary,
    alternates: {
      canonical: `https://skavia-bd.vercel.app/branches/${branch.slug}`,
    },
  };
}

export default async function DynamicBranchPage({
  params,
}: {
  params: Promise<{ code: string }>;
}) {
  const { code } = await params;
  const slug = code.trim().toLowerCase();

  if (slug === 'home') redirect('/branches/home');
  if (slug === 'tech' || slug === 'technical') redirect('/branches/technical');
  if (slug === 'corp') redirect('/branches/biz');

  const branch = BRANCH_LANDING_MAP[slug];
  if (!branch) {
    notFound();
  }

  const snapshot = await getPublicLiveSnapshot();
  return <BranchDetailScreen branch={branch} services={snapshot.services} />;
}
