import type { Metadata } from 'next';
import { FaqScreen } from '@/features/public-website/screens/FaqScreen';

export const metadata: Metadata = {
  title: 'Frequently Asked Questions (FAQ) — Services, OTP & Billing | SKAVIA',
  description:
    'Find answers about SKAVIA booking confirmations, payment records, specialist requests, and commercial project inquiries.',
};

export default function FaqPage() {
  return <FaqScreen />;
}
