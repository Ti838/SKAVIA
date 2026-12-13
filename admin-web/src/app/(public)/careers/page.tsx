import type { Metadata } from 'next';
import { CareersScreen } from '@/features/public-website/screens/CareersScreen';

export const metadata: Metadata = {
  title: 'Careers & Corporate Openings | SKAVIA',
  description:
    'Explore corporate, operations, and engineering openings published live by SKAVIA HR.',
};

export default function CareersPage() {
  return <CareersScreen />;
}