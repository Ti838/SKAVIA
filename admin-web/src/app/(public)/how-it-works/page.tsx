import type { Metadata } from 'next';
import { HowItWorksScreen } from '@/features/public-website/screens/HowItWorksScreen';

export const metadata: Metadata = {
  title: 'How SKAVIA Works — Service Request and Booking Flow | SKAVIA',
  description:
    'Learn how service requests, assignment status, in-app confirmations, and payment records appear in the SKAVIA workflow.',
};

export default function HowItWorksPage() {
  return <HowItWorksScreen />;
}
