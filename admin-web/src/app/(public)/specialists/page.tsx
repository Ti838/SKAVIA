import type { Metadata } from 'next';
import { SpecialistsScreen } from '@/features/public-website/screens/SpecialistsScreen';

export const metadata: Metadata = {
  title: 'For Skilled Specialists — Work and Settlement Information | SKAVIA',
  description:
    'Learn about specialist profiles, assignment eligibility, booking rates, payout requests, and the review workflow in SKAVIA.',
};

export default function SpecialistsPage() {
  return <SpecialistsScreen />;
}
