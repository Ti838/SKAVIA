import type { Metadata } from 'next';
import { ExperienceScreen } from '@/features/public-website/screens/ExperienceScreen';

export const metadata: Metadata = {
  title: 'Customer Experience & Trust Guarantees — Safety, OTP & Escrow | SKAVIA',
  description:
    'Discover how SKAVIA protects households and commercial clients across Bangladesh with NID review, 4-digit arrival handshake OTP, and server-verified SSLCommerz payment workflows.',
};

export default function ExperiencePage() {
  return <ExperienceScreen />;
}
