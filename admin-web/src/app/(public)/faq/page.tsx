import type { Metadata } from 'next';
import { FaqScreen } from '@/features/public-website/screens/FaqScreen';

export const metadata: Metadata = {
  title: 'Frequently Asked Questions (FAQ) — Services, OTP & Billing | SKAVIA',
  description:
    'Find answers to questions regarding SKAVIA: 4-digit arrival handshake OTP, SSLCommerz billing, 85/15 revenue share, and commercial contracts.',
};

export default function FaqPage() {
  return <FaqScreen />;
}
