import type { ReactNode } from 'react';
import { PublicThemeProvider } from '@/features/public-website/components/PublicThemeProvider';
import { PlatformFooter } from '@/components/navigation/PlatformFooter';

export default function UserPortalLayout({ children }: { children: ReactNode }) {
  return (
    <PublicThemeProvider>
      <div className="min-h-screen flex flex-col">
        <div className="flex-1">{children}</div>
        <PlatformFooter />
      </div>
    </PublicThemeProvider>
  );
}
