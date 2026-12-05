import type { ReactNode } from 'react';
import { PublicThemeProvider } from '@/features/public-website/components/PublicThemeProvider';

export const dynamic = 'force-dynamic';

export default function StaffPortalLayout({ children }: { children: ReactNode }) {
  return (
    <PublicThemeProvider>
      <div className="min-h-screen bg-neutral-50 dark:bg-black text-neutral-900 dark:text-neutral-100 p-4 sm:p-8">
        <div className="max-w-7xl mx-auto">{children}</div>
      </div>
    </PublicThemeProvider>
  );
}
