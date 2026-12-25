import type { Metadata } from 'next';
import { PublishedPolicyPage } from '@/features/legal/PublishedPolicyPage';

export const metadata: Metadata = {
  title: 'Community Guidelines & Safety Standards',
  description:
    'Standards of conduct, identity verification, safe use of completion codes, and fair dealing across the SKAVIA ecosystem.',
  alternates: {
    canonical: 'https://skavia-bd.vercel.app/community-guidelines',
  },
};

export default function CommunityGuidelinesPage() {
  return (
    <PublishedPolicyPage
      policyCode="SKV-LEGAL-COMMUNITY"
      fallbackTitle="SKAVIA Community Guidelines"
      fallbackSummary="All clients, specialists, businesses, and team leaders must uphold verified identity accuracy, respectful communication in booking chat, transparent on-platform quoting, and zero off-platform payments that avoid SKAVIA’s protections."
    />
  );
}
