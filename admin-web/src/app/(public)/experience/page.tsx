import type { Metadata } from 'next';
import { ExperienceScreen } from '@/features/public-website/screens/ExperienceScreen';

export const metadata: Metadata = {
  title: 'Customer Experience & Booking Records | SKAVIA',
  description:
    'Review the booking confirmation, payment status, support, and finance records available in SKAVIA.',
};

export default function ExperiencePage() {
  return <ExperienceScreen />;
}
