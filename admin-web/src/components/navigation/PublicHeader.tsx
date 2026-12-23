'use client';

import { useState } from 'react';
import Link from 'next/link';
import { usePathname } from 'next/navigation';
import {
  ChevronDown,
  Menu,
  Smartphone,
} from 'lucide-react';
import { SkaviaBrandMark } from '@/components/brand/SkaviaBrandMark';
import { SakugaLink } from '@/components/sakuga';
import { VercelThemeToggle, type ThemeMode } from '@/components/theme/VercelThemeToggle';
import { MobileNavDrawer } from './MobileNavDrawer';

interface PublicHeaderProps {
  themeMode: 'system' | 'light' | 'dark';
  onCycleTheme: () => void;
  setThemeMode?: (mode: 'system' | 'light' | 'dark') => void;
  onDownloadClick?: () => void;
}

export function PublicHeader({
  themeMode,
  onCycleTheme,
  setThemeMode,
  onDownloadClick,
}: PublicHeaderProps) {
  const pathname = usePathname();
  const [mobileMenuOpen, setMobileMenuOpen] = useState(false);
  const [servicesMenuOpen, setServicesMenuOpen] = useState(false);

  const branches = [
    { code: 'HOME', name: 'SKAVIA Home', desc: 'Plumbing, leak detection, sanitary & cleaning', href: '/branches/home' },
    { code: 'TECH', name: 'SKAVIA Technical', desc: 'HVAC cooling, gas charging & electrical', href: '/branches/technical' },
    { code: 'AGRI', name: 'SKAVIA Agriculture', desc: 'Drip irrigation & pump automation', href: '/branches/agri' },
    { code: 'LOGI', name: 'SKAVIA Logistics', desc: 'Trade equipment transport & dispatch', href: '/branches/logi' },
    { code: 'DIGI', name: 'SKAVIA Digital', desc: 'Cat6 cabling, PoE CCTV & POS networking', href: '/branches/digi' },
    { code: 'BIZ', name: 'SKAVIA Business', desc: 'Turnkey commercial fit-outs & SLAs', href: '/branches/biz' },
    { code: 'CONS', name: 'SKAVIA Construction', desc: 'Civil renovation & gypsum partitions', href: '/branches/cons' },
    { code: 'EVNT', name: 'SKAVIA Events', desc: 'Staging & high-voltage power distribution', href: '/branches/evnt' },
  ];

  const navLinks = [
    { label: 'About', href: '/about' },
    { label: 'Branches', href: '/our-branches' },
    { label: 'Services', href: '/services-catalog', hasDropdown: true },
    { label: 'How It Works', href: '/how-it-works' },
    { label: 'Trust & Safety', href: '/experience' },
    { label: 'Specialists', href: '/specialists' },
    { label: 'Enterprise', href: '/business' },
    { label: 'FAQ', href: '/faq', hideOnLg: true },
    { label: 'Contact', href: '/contact' },
  ];

  const handleSelectTheme = (mode: ThemeMode) => {
    if (setThemeMode) {
      setThemeMode(mode);
    } else {
      onCycleTheme();
    }
  };

  return (
    <>
      <header
        className="sticky top-0 z-40 border-b backdrop-blur-xl transition-colors duration-200"
        style={{
          backgroundColor: 'rgb(var(--bg-surface-rgb) / 0.88)',
          borderColor: 'var(--border-subtle)',
        }}
      >
        <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 h-16 flex items-center justify-between gap-2 sm:gap-4">
          {/* Brand Logo & Wordmark */}
          <div className="flex items-center gap-3 sm:gap-4 shrink-0 min-w-0">
            <Link
              href="/"
              className="group flex items-center gap-2.5 shrink-0 transition-opacity hover:opacity-90"
              aria-label="SKAVIA Home"
            >
              <SkaviaBrandMark variant="emblem" size={28} priority />
              <div className="flex flex-col">
                <span className="font-heading font-extrabold text-base tracking-tight leading-none text-neutral-950 dark:text-white">
                  SKAVIA
                </span>
                <span className="text-[10px] font-mono tracking-wider text-neutral-500 dark:text-neutral-400 hidden xl:inline uppercase">
                  Workforce &amp; Services
                </span>
              </div>
            </Link>
          </div>

          {/* Desktop Navigation Links (>= 1024px) - Pro-Level Single-Line Non-Wrapping */}
          <nav
            aria-label="Public Site Navigation"
            className="hidden lg:flex items-center gap-0.5 xl:gap-1 text-[13px] font-medium shrink-0"
          >
            {navLinks.map((link) => {
              const isActive =
                pathname === link.href ||
                (link.href !== '/' && pathname.startsWith(`${link.href}/`));

              const visibilityClass = link.hideOnLg ? 'hidden xl:inline-flex' : 'inline-flex';

              if (link.hasDropdown) {
                return (
                  <div
                    key={link.href}
                    className={`relative ${visibilityClass}`}
                    onMouseEnter={() => setServicesMenuOpen(true)}
                    onMouseLeave={() => setServicesMenuOpen(false)}
                  >
                    <Link
                      href={link.href}
                      className={`inline-flex items-center gap-1 px-2.5 py-1.5 rounded-full whitespace-nowrap shrink-0 transition-all leading-none ${
                        isActive
                          ? 'bg-neutral-100 text-neutral-950 dark:bg-white/10 dark:text-white font-semibold'
                          : 'text-neutral-600 hover:text-neutral-950 dark:text-neutral-400 dark:hover:text-white hover:bg-neutral-100/80 dark:hover:bg-neutral-800/60'
                      }`}
                    >
                      <span className="whitespace-nowrap">{link.label}</span>
                      <ChevronDown className="h-3 w-3 opacity-60 transition-transform group-hover:rotate-180 shrink-0" />
                    </Link>

                    {servicesMenuOpen && (
                      <div className="absolute left-1/2 -translate-x-1/2 top-full pt-2 w-80 sm:w-96 z-50 animate-in fade-in slide-in-from-top-1 duration-150">
                        <div
                          className="rounded-2xl border p-3 shadow-2xl space-y-1"
                          style={{
                            backgroundColor: 'var(--bg-surface)',
                            borderColor: 'var(--border-subtle)',
                          }}
                        >
                          <div className="px-2 py-1.5 border-b border-neutral-100 dark:border-[var(--border-subtle)]/80 flex items-center justify-between">
                            <span className="text-[11px] font-mono uppercase tracking-wider text-[var(--text-muted)] font-semibold">
                              Published Specialization Branches
                            </span>
                            <Link
                              href="/services-catalog"
                              className="text-[11px] font-semibold text-[var(--brand-primary)] dark:text-[var(--brand-primary)] hover:underline"
                            >
                              View Catalog
                            </Link>
                          </div>
                          <div className="grid grid-cols-1 gap-1 max-h-80 overflow-y-auto py-1">
                            {branches.map((branch) => (
                              <Link
                                key={branch.code}
                                href={branch.href}
                                className="group/item flex items-start gap-2.5 p-2 rounded-xl hover:bg-[var(--bg-surface-subtle)] transition-colors"
                              >
                                <span className="font-mono text-[10px] font-bold px-1.5 py-0.5 rounded-md bg-[var(--bg-surface-subtle)] text-[var(--text-secondary)] shrink-0 mt-0.5">
                                  {branch.code}
                                </span>
                                <div className="flex flex-col min-w-0">
                                  <span className="text-xs font-semibold text-[var(--text-primary)] group-hover/item:text-[var(--brand-primary)] transition-colors truncate">
                                    {branch.name}
                                  </span>
                                  <span className="text-[11px] text-[var(--text-muted)] line-clamp-1">
                                    {branch.desc}
                                  </span>
                                </div>
                              </Link>
                            ))}
                          </div>
                        </div>
                      </div>
                    )}
                  </div>
                );
              }

              return (
                <Link
                  key={link.href}
                  href={link.href}
                  className={`${visibilityClass} items-center px-2.5 py-1.5 rounded-full whitespace-nowrap shrink-0 transition-all leading-none ${
                    isActive
                      ? 'bg-[var(--bg-surface-subtle)] text-[var(--text-primary)] font-semibold'
                      : 'text-[var(--text-secondary)] hover:text-[var(--text-primary)] hover:bg-[var(--bg-surface-subtle)]'
                  }`}
                >
                  <span className="whitespace-nowrap">{link.label}</span>
                </Link>
              );
            })}
          </nav>

          {/* Right Action Controls */}
          <div className="flex items-center gap-1.5 sm:gap-3 shrink-0">
            {/* Segmented Vercel Theme Switcher - Visible >=380px (also available in MobileNavDrawer for 320px) */}
            <div className="hidden min-[380px]:flex">
              <VercelThemeToggle
                themeMode={themeMode}
                onSelectTheme={handleSelectTheme}
                compact
              />
            </div>

            {/* High-Contrast Primary CTA (Vercel Style) */}
            <SakugaLink
              href="/download"
              onClick={onDownloadClick}
              className="inline-flex items-center gap-1.5 rounded-full px-3.5 py-1.5 text-xs font-semibold shadow-xs whitespace-nowrap shrink-0 active:scale-[0.98] hover:brightness-110 transition"
              style={{
                backgroundColor: 'var(--brand-primary)',
                color: 'var(--on-brand-primary)',
              }}
            >
              <Smartphone className="h-3.5 w-3.5" />
              <span className="hidden sm:inline">Get Mobile App</span>
              <span className="sm:hidden">Get App</span>
            </SakugaLink>

            {/* Mobile Hamburger Button (< 1024px) */}
            <button
              type="button"
              onClick={() => setMobileMenuOpen(true)}
              aria-label="Open navigation menu"
              aria-expanded={mobileMenuOpen}
              className="lg:hidden inline-flex items-center justify-center h-8 w-8 rounded-full border border-[var(--border-subtle)] text-[var(--text-secondary)] hover:bg-[var(--bg-surface-subtle)] transition shrink-0"
            >
              <Menu className="h-4 w-4" />
            </button>
          </div>
        </div>
      </header>

      {/* Accessible Slide-Over Mobile Drawer */}
      <MobileNavDrawer
        isOpen={mobileMenuOpen}
        onClose={() => setMobileMenuOpen(false)}
        onDownloadClick={onDownloadClick}
        themeMode={themeMode}
        onCycleTheme={onCycleTheme}
      />
    </>
  );
}
