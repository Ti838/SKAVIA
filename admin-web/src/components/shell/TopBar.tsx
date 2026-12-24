'use client';

import { useEffect, useState } from 'react';
import { useRouter } from 'next/navigation';
import { Building2, LogOut, Menu, Search, ShieldCheck, Sparkles } from 'lucide-react';
import { AiCopilotDrawer } from './AiCopilotDrawer';
import { signOutFirebaseClient } from '@/lib/firebase-client';
import { useAdminSession } from './SessionProvider';
import { CommandPalette } from './CommandPalette';
import { useTranslation } from '@/lib/l10n/LanguageContext';
import { VercelThemeToggle, type ThemeMode } from '@/components/theme/VercelThemeToggle';

export function TopBar({ onOpenMobileNav }: { onOpenMobileNav: () => void }) {
  const router = useRouter();
  const { session, availableBranches, selectedBranchId, setSelectedBranchId, openStepUp } =
    useAdminSession();
  const { isBengali, toggleLanguage } = useTranslation();
  const [paletteOpen, setPaletteOpen] = useState(false);
  const [aiOpen, setAiOpen] = useState(false);
  const [themeMode, setThemeMode] = useState<ThemeMode>('system');
  const [systemDark, setSystemDark] = useState(true);

  useEffect(() => {
    let saved: string | null = null;
    try {
      saved = window.localStorage.getItem('skavia-theme') || window.localStorage.getItem('skavia_admin_theme');
    } catch {}
    if (saved === 'system' || saved === 'light' || saved === 'dark') setThemeMode(saved);

    const mediaQuery = window.matchMedia?.('(prefers-color-scheme: dark)');
    setSystemDark(mediaQuery?.matches ?? false);
    const handleChange = (event: MediaQueryListEvent) => setSystemDark(event.matches);
    mediaQuery?.addEventListener('change', handleChange);
    return () => mediaQuery?.removeEventListener('change', handleChange);
  }, []);

  const dark = themeMode === 'dark' || (themeMode === 'system' && systemDark);

  useEffect(() => {
    if (dark) {
      document.documentElement.setAttribute('data-theme', 'dark');
      document.documentElement.classList.add('dark');
    } else {
      document.documentElement.setAttribute('data-theme', 'light');
      document.documentElement.classList.remove('dark');
    }
  }, [dark]);

  useEffect(() => {
    const onKey = (e: KeyboardEvent) => {
      if ((e.metaKey || e.ctrlKey) && e.key.toLowerCase() === 'k') {
        e.preventDefault();
        setPaletteOpen((v) => !v);
      }
      if ((e.metaKey || e.ctrlKey) && e.key.toLowerCase() === 'j') {
        e.preventDefault();
        setAiOpen((v) => !v);
      }
    };
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  }, []);

  function handleThemeChange(mode: ThemeMode) {
    setThemeMode(mode);
    try {
      window.localStorage.setItem('skavia-theme', mode);
      window.localStorage.setItem('skavia_admin_theme', mode);
    } catch {}
  }

  async function handleLogout() {
    await fetch('/api/admin/auth/logout', { method: 'POST', credentials: 'include' }).catch(
      () => {}
    );
    await signOutFirebaseClient();
    router.replace('/login');
  }

  const stepUpActive =
    Boolean(session.stepUpExpiresAt) &&
    new Date(session.stepUpExpiresAt as string).getTime() > Date.now();

  return (
    <>
      <header
        className="sticky top-0 z-30 h-16 border-b px-3 sm:px-4 lg:px-6 flex items-center justify-between gap-2 sm:gap-3"
        style={{
          backgroundColor: 'var(--bg-surface)',
          borderColor: 'var(--border-subtle)',
        }}
      >
        <div className="flex items-center gap-3 min-w-0">
          <button
            type="button"
            onClick={onOpenMobileNav}
            aria-label="Open navigation menu"
            className="lg:hidden rounded-lg p-2 border hover:bg-slate-100 dark:hover:bg-slate-800"
            style={{ borderColor: 'var(--border-subtle)' }}
          >
            <Menu className="h-4 w-4" />
          </button>

          <div className="flex items-center gap-2 min-w-0">
            <Building2 className="h-4 w-4 shrink-0 text-blue-700 dark:text-sky-400" />
            {session.branchScoped ? (
              <span
                data-testid="branch-scope-indicator"
                className="inline-flex items-center gap-1.5 rounded-full bg-amber-50 dark:bg-amber-950/50 border border-amber-200 dark:border-amber-800/70 px-3 py-1 text-xs font-semibold text-amber-900 dark:text-amber-200 truncate"
              >
                {isBengali ? 'শাখার পরিধি:' : 'Branch Scope:'}{' '}
                {session.assignedBranches.map((b) => b.name).join(', ') || (isBengali ? 'অনর্ধারিত' : 'Unassigned')}
              </span>
            ) : (
              <div className="flex items-center gap-2">
                <label htmlFor="branch-scope-select" className="sr-only">
                  SKAVIA Branch Context
                </label>
                <select
                  id="branch-scope-select"
                  data-testid="branch-scope-select"
                  value={selectedBranchId}
                  onChange={(e) => setSelectedBranchId(e.target.value)}
                  className="max-w-[100px] sm:max-w-[175px] xl:max-w-[240px] truncate rounded-lg border px-2 sm:px-2.5 py-1.5 text-xs font-semibold outline-none focus:ring-2 focus:ring-blue-500"
                  style={{
                    backgroundColor: 'var(--bg-canvas)',
                    borderColor: 'var(--border-subtle)',
                    color: 'var(--text-primary)',
                  }}
                >
                  <option value="">
                    {isBengali ? 'সকল স্ক্যাভিয়া শাখা (গ্লোবাল)' : 'All SKAVIA Branches (Global)'}
                  </option>
                  {availableBranches.map((b) => (
                    <option key={b.branch_id} value={b.branch_id}>
                      {b.name} ({b.code})
                    </option>
                  ))}
                </select>
              </div>
            )}
          </div>
        </div>

        <div className="flex items-center gap-1.5 sm:gap-2 shrink-0">
          <button
            type="button"
            onClick={() => setPaletteOpen(true)}
            className="hidden sm:inline-flex items-center gap-2 whitespace-nowrap shrink-0 rounded-lg border px-3 py-1.5 text-xs transition hover:border-blue-400"
            style={{
              backgroundColor: 'var(--bg-canvas)',
              borderColor: 'var(--border-subtle)',
              color: 'var(--text-muted)',
            }}
          >
            <Search className="h-3.5 w-3.5" />
            <span>{isBengali ? 'অনুসন্ধান...' : 'Search...'}</span>
            <kbd className="whitespace-nowrap shrink-0 rounded bg-[var(--bg-surface-subtle)] px-1.5 py-0.5 text-[10px] font-mono-code text-[var(--text-secondary)]">
              Ctrl K
            </kbd>
          </button>

          <span
            data-testid="portal-identity"
            aria-label={
              session.isPrimarySuperAdmin
                ? (isBengali ? 'সুপার অ্যাডমিন পোর্টাল' : 'Super Admin Portal')
                : session.primaryRole === 'Company Admin'
                  ? (isBengali ? 'কোম্পানি অ্যাডমিন পোর্টাল' : 'Company Admin Portal')
                  : session.primaryRole === 'Branch Manager'
                    ? (isBengali ? 'ব্রাঞ্চ ম্যানেজার পোর্টাল' : 'Branch Manager Portal')
                    : (isBengali ? 'অ্যাডমিন পোর্টাল' : 'Admin Portal')
            }
            className="hidden sm:inline-flex items-center gap-1.5 whitespace-nowrap shrink-0 rounded-full border border-blue-500/20 bg-blue-500/10 px-2.5 py-1.5 text-[10px] font-semibold text-blue-800 dark:text-blue-200"
          >
            <ShieldCheck className="h-3.5 w-3.5 shrink-0" />
            <span className="hidden sm:inline">
              {session.isPrimarySuperAdmin
                ? (isBengali ? 'সুপার অ্যাডমিন পোর্টাল' : 'SUPER ADMIN PORTAL')
                : session.primaryRole === 'Company Admin'
                  ? (isBengali ? 'কোম্পানি অ্যাডমিন পোর্টাল' : 'COMPANY ADMIN PORTAL')
                  : session.primaryRole === 'Branch Manager'
                    ? (isBengali ? 'ব্রাঞ্চ ম্যানেজার পোর্টাল' : 'BRANCH MANAGER PORTAL')
                    : (isBengali ? 'অ্যাডমিন পোর্টাল' : 'ADMIN PORTAL')}
            </span>
          </span>

          <button
            type="button"
            onClick={openStepUp}
            title={isBengali ? 'স্টেপ-আপ এমএফএ অনুমোদন' : 'Manage Step-Up MFA Authorization'}
            className={`hidden md:inline-flex items-center gap-1.5 whitespace-nowrap shrink-0 rounded-full border px-2.5 py-1 text-xs font-medium ${
              stepUpActive
                ? 'bg-emerald-50 dark:bg-emerald-950/50 border-emerald-200 dark:border-emerald-800/70 text-emerald-800 dark:text-emerald-200'
                : 'bg-[var(--bg-surface-subtle)] border-[var(--border-subtle)] text-[var(--text-secondary)]'
            }`}
          >
            <ShieldCheck className="h-3.5 w-3.5" />
            {stepUpActive
              ? isBengali ? 'স্টেপ-আপ নিশ্চিত' : 'Step-Up Verified'
              : isBengali ? 'স্টেপ-আপ যাচাই' : 'Verify Step-Up'}
          </button>

          <button
            type="button"
            onClick={() => setAiOpen(true)}
            title="SKAVIA AI Copilot (Ctrl+J)"
            aria-label="Open SKAVIA AI Copilot"
            className="hidden sm:inline-flex items-center gap-1 whitespace-nowrap shrink-0 rounded-lg border px-2.5 py-1.5 text-xs font-medium hover:bg-[var(--bg-surface-subtle)] transition"
            style={{ borderColor: 'var(--border-subtle)' }}
          >
            <Sparkles className="h-3.5 w-3.5" style={{ color: 'var(--brand-primary)' }} />
            <span>AI</span>
          </button>

          <VercelThemeToggle
            themeMode={themeMode}
            onSelectTheme={handleThemeChange}
            labels={{
              system: isBengali ? 'সিস্টেম' : 'System',
              light: isBengali ? 'লাইট' : 'Light',
              dark: isBengali ? 'ডার্ক' : 'Dark',
            }}
            compact
          />

          <button
            type="button"
            onClick={toggleLanguage}
            aria-label={isBengali ? 'Switch language to English' : 'Switch language to Bengali'}
            className="whitespace-nowrap shrink-0 rounded-lg border px-2.5 py-1.5 text-xs font-semibold hover:bg-slate-100 dark:hover:bg-slate-800"
            style={{ borderColor: 'var(--border-subtle)' }}
          >
            {isBengali ? 'EN' : 'বাংলা'}
          </button>

          <button
            type="button"
            onClick={handleLogout}
            className="inline-flex items-center gap-1.5 whitespace-nowrap shrink-0 rounded-lg border px-2.5 py-1.5 text-xs font-medium hover:bg-red-50 dark:hover:bg-red-950/40 hover:text-red-700 dark:hover:text-red-300 hover:border-red-200 dark:hover:border-red-800/70 transition"
            style={{ borderColor: 'var(--border-subtle)' }}
          >
            <LogOut className="h-3.5 w-3.5" />
            <span className="hidden sm:inline">{isBengali ? 'লগআউট' : 'Sign Out'}</span>
          </button>
        </div>
      </header>

      <CommandPalette open={paletteOpen} onClose={() => setPaletteOpen(false)} />
      <AiCopilotDrawer open={aiOpen} onClose={() => setAiOpen(false)} />
    </>
  );
}

