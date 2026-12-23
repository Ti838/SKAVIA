import type { Metadata } from 'next';
import { PublishedPolicyPage } from '@/features/legal/PublishedPolicyPage';

export const metadata: Metadata = {
  title: 'Cookie & Session Storage Policy',
  description:
    'How SKAVIA uses essential HTTP-only authentication cookies, theme preferences, and security session tokens.',
  alternates: {
    canonical: 'https://skavia-bd.vercel.app/cookie-policy',
  },
};

export default function CookiePolicyPage() {
  return (
    <PublishedPolicyPage
      policyCode="SKV-LEGAL-COOKIE"
      fallbackTitle="SKAVIA Cookie & Session Storage Policy"
      fallbackSummary="SKAVIA uses strictly necessary HTTP-only signed session cookies for administrative authentication and local storage for theme (light/dark/system) and language preferences. Third-party advertising trackers are not used."
    />
  );
}
