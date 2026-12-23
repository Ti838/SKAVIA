import type { Metadata } from 'next';
import { PublishedPolicyPage } from '@/features/legal/PublishedPolicyPage';

export const metadata: Metadata = {
  title: 'Refund & Cancellation Policy',
  description:
    'Learn how SKAVIA escrow cancellations, arrival OTP disputes, and maker-checker proportional refunds work.',
  alternates: {
    canonical: 'https://skavia-bd.vercel.app/refund-policy',
  },
};

export default function RefundPolicyPage() {
  return (
    <PublishedPolicyPage
      policyCode="SKV-LEGAL-REFUND"
      fallbackTitle="SKAVIA Refund & Cancellation Policy"
      fallbackSummary="Escrow funds remain protected until physical arrival OTP verification and completion sign-off. Approved cancellations and dispute settlements are processed via Finance Maker-Checker proportional refund recovery."
    />
  );
}
