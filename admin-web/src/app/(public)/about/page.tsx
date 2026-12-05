import type { Metadata } from 'next';
import { AboutScreen } from '@/features/public-website/screens/AboutScreen';

export const metadata: Metadata = {
  title: 'About SKAVIA — Accountable Service & Workforce Enterprise in Bangladesh',
  description:
    'Learn about SKAVIA: Bangladesh’s accountable workforce and services platform operating across 8 specialization branches with verified technicians, 4-digit arrival handshake OTP, and 85/15 escrow protection.',
};

export default function AboutPage() {
  return <AboutScreen />;
}
