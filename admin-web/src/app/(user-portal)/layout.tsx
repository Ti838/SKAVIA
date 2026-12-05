import type { ReactNode } from 'react';
import { PublicThemeProvider } from '@/features/public-website/components/PublicThemeProvider';

export default function UserPortalLayout({ children }: { children: ReactNode }) {
  return <PublicThemeProvider>{children}</PublicThemeProvider>;
}
