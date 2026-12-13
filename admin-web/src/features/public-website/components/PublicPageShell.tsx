'use client';

import { type ReactNode } from 'react';
import { PublicHeader } from '@/components/navigation/PublicHeader';
import { PublicFooter } from '@/components/navigation/PublicFooter';
import { usePublicTheme } from './PublicThemeProvider';
import type { PublicThemeTokens } from '../data/public-site-data';

interface PublicPageShellProps {
  children: (tokens: PublicThemeTokens) => ReactNode;
}

export function PublicPageShell({ children }: PublicPageShellProps) {
  const { themeMode, cycleTheme, setThemeMode, tokens } = usePublicTheme();

  return (
    <div
      suppressHydrationWarning
      className="min-h-screen transition-colors duration-200 overflow-x-clip"
      style={{ backgroundColor: 'var(--bg-canvas)', color: 'var(--text-primary)' }}
    >
      <PublicHeader
        themeMode={themeMode}
        onCycleTheme={cycleTheme}
        setThemeMode={setThemeMode}
      />
      <main className="w-full">{children(tokens)}</main>
      <PublicFooter />
    </div>
  );
}
