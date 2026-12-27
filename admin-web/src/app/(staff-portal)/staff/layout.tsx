import type { ReactNode } from 'react';
import { PublicThemeProvider } from '@/features/public-website/components/PublicThemeProvider';
import { PlatformFooter } from '@/components/navigation/PlatformFooter';

export const dynamic = 'force-dynamic';

export default function StaffPortalLayout({ children }: { children: ReactNode }) {
  return (
    <PublicThemeProvider>
      <div className="min-h-screen flex flex-col bg-[var(--bg-surface-subtle)] dark:bg-[var(--bg-canvas)] text-[var(--text-primary)] p-4 sm:p-8">
        <div className="max-w-7xl mx-auto w-full flex-1">{children}</div>
        <PlatformFooter />
      </div>
    </PublicThemeProvider>
  );
}
