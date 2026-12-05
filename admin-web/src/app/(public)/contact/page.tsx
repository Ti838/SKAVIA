import type { Metadata } from 'next';
import { ContactScreen } from '@/features/public-website/screens/ContactScreen';

export const metadata: Metadata = {
  title: 'Contact SKAVIA — Central Operations Desk & Headquarters | SKAVIA',
  description:
    'Contact SKAVIA operations support in Dhaka, Bangladesh. Support email, booking dispute channels, and enterprise inquiries.',
};

export default function ContactPage() {
  return <ContactScreen />;
}
