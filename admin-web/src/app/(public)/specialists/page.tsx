import type { Metadata } from 'next';
import { SpecialistsScreen } from '@/features/public-website/screens/SpecialistsScreen';

export const metadata: Metadata = {
  title: 'For Skilled Specialists — 85% Direct Pay & Transparent Settlements | SKAVIA',
  description:
    'Join SKAVIA as a verified field trade specialist across Bangladesh. Enjoy 85% direct earnings share, transparent 15% platform fee, bank and bKash/Nagad settlements, and structured project workflows.',
};

export default function SpecialistsPage() {
  return <SpecialistsScreen />;
}
