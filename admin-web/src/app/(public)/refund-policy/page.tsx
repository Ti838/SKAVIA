import type { Metadata } from 'next';
import { PublishedPolicyPage } from '@/features/legal/PublishedPolicyPage';

export const metadata: Metadata = {
  title: 'Refund & Cancellation Policy',
  description:
    'How cancellations, disputes and refunds work on SKAVIA.',
  alternates: {
    canonical: 'https://skavia-bd.vercel.app/refund-policy',
  },
};

export default function RefundPolicyPage() {
  return (
    <PublishedPolicyPage
      policyCode="SKV-LEGAL-REFUND"
      fallbackTitle="SKAVIA Refund & Cancellation Policy"
      fallbackSummary="Payments are held until you confirm the finished work with your code. Our finance team reviews approved cancellations and refunds."
    />
  );
}
