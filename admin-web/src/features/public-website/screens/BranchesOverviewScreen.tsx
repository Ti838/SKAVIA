'use client';

import Link from 'next/link';
import { ArrowRight, Building2, Home, Layers, Smartphone, Zap } from 'lucide-react';
import { HeroAtmosphere } from '../components/HeroAtmosphere';
import { PublicPageShell } from '../components/PublicPageShell';
import { SakugaLink } from '@/components/sakuga';
import type { DbBranchRow, PublicServiceDetail } from '../data/services-catalog-data';

export function BranchesOverviewScreen({
  liveBranches = [],
  liveServices = [],
}: {
  liveBranches?: DbBranchRow[];
  liveServices?: PublicServiceDetail[];
}) {
  const serviceCountByBranch = liveServices.reduce<Record<string, number>>((acc, s) => {
    acc[s.branchCode] = (acc[s.branchCode] ?? 0) + 1;
    return acc;
  }, {});

  const featuredHighlights = [
    {
      code: 'HOME',
      title: 'SKAVIA Home',
      href: '/branches/home',
      icon: Home,
      accent: '#15E7CA',
      summary:
        'Residential plumbing, sanitary diagnostics, domestic electrical balancing, carpentry, and home maintenance.',
    },
    {
      code: 'TECH',
      title: 'SKAVIA Technical',
      href: '/branches/technical',
      icon: Zap,
      accent: '#3898EC',
      summary:
        'HVAC & cooling engineering, commercial electrical panels, IP surveillance, and structured IT infrastructure.',
    },
  ];

  return (
    <PublicPageShell>
      {(t) => (
        <div className="space-y-16 pb-16 sm:pb-24">
          <section className="relative px-4 sm:px-6 lg:px-8 pt-6 pb-12 sm:pt-8 sm:pb-16 overflow-hidden">
            <HeroAtmosphere dark={t.dark} variant="subpage" />

            <div className="max-w-4xl mx-auto text-center space-y-4 relative z-10">
              <h1 className="font-heading font-extrabold text-3xl sm:text-5xl lg:text-6xl tracking-tight text-neutral-900 dark:text-white">
                SKAVIA Branches
                <span className="block mt-1 sm:mt-2 bg-gradient-to-r from-[#003399] via-[#3898EC] to-[#15E7CA] bg-clip-text text-transparent">
                  Specialized Operations &amp; Coverage.
                </span>
              </h1>

              <p className="mt-4 text-base sm:text-lg leading-relaxed max-w-2xl mx-auto text-neutral-600 dark:text-neutral-400">
                Explore SKAVIA Home, SKAVIA Technical, and all officially configured active branches published in the service catalog.
              </p>

              <div className="pt-2 flex flex-wrap items-center justify-center gap-4">
                <SakugaLink
                  href="/download"
                  className="inline-flex items-center gap-2 px-6 py-3 rounded-full text-xs sm:text-sm font-semibold text-white shadow-lg shadow-blue-900/20 bg-gradient-to-r from-[#003399] to-[#06B6D4] hover:brightness-110 transition-all active:scale-[0.98]"
                >
                  <Smartphone className="h-4 w-4" />
                  <span>Request Service in Mobile App</span>
                  <ArrowRight className="h-4 w-4" />
                </SakugaLink>
                <SakugaLink
                  href="/services-catalog"
                  className={`inline-flex items-center gap-2 px-6 py-3 rounded-full text-xs sm:text-sm font-semibold border transition-all active:scale-[0.98] ${
                    t.dark
                      ? 'border-slate-800 bg-slate-900/80 text-white hover:bg-slate-800'
                      : 'border-slate-300 bg-white text-slate-900 hover:bg-slate-50'
                  }`}
                >
                  <Layers className="h-4 w-4" />
                  <span>Browse Services Catalog</span>
                </SakugaLink>
              </div>
            </div>
          </section>

          <section className="px-4 sm:px-6 lg:px-8">
            <div className="max-w-6xl mx-auto space-y-6">
              <div className="space-y-1">
                <span className="text-xs font-mono-code uppercase tracking-wider text-[#3898EC] font-semibold">
                  CORE SPECIALIZATION BRANCHES
                </span>
                <h2 className={`text-2xl sm:text-3xl font-extrabold ${t.textPrimary}`}>
                  Flagship Branch Divisions
                </h2>
              </div>

              <div className="grid grid-cols-1 md:grid-cols-2 gap-6">
                {featuredHighlights.map((item) => {
                  const Icon = item.icon;
                  return (
                    <Link
                      key={item.code}
                      href={item.href}
                      className={`group rounded-3xl border p-8 space-y-4 transition-all hover:border-[#3898EC]/50 ${t.railBorder} ${t.cardBg} shadow-lg`}
                    >
                      <div className="flex items-center justify-between">
                        <div
                          className="h-12 w-12 rounded-2xl flex items-center justify-center"
                          style={{ backgroundColor: `${item.accent}18`, color: item.accent }}
                        >
                          <Icon className="h-6 w-6" />
                        </div>
                        <span className="rounded-full border border-[var(--border-subtle)] px-3 py-1 font-mono-code text-xs font-bold">
                          {item.code}
                        </span>
                      </div>
                      <h3 className={`text-xl font-bold ${t.textPrimary} group-hover:text-[var(--brand-primary)] transition-colors`}>
                        {item.title}
                      </h3>
                      <p className={`text-sm leading-relaxed ${t.textSecondary}`}>{item.summary}</p>
                      <span className="inline-flex items-center gap-1.5 text-xs font-semibold text-[var(--brand-primary)]">
                        <span>Explore {item.title}</span>
                        <ArrowRight className="h-3.5 w-3.5" />
                      </span>
                    </Link>
                  );
                })}
              </div>
            </div>
          </section>

          <section className="px-4 sm:px-6 lg:px-8">
            <div className="max-w-6xl mx-auto space-y-6">
              <div className="space-y-1">
                <span className="text-xs font-mono-code uppercase tracking-wider text-[#15E7CA] font-semibold">
                  OFFICIAL PUBLISHED BRANCHES
                </span>
                <h2 className={`text-2xl sm:text-3xl font-extrabold ${t.textPrimary}`}>
                  {liveBranches.length} Active Configured Branches
                </h2>
                <p className={`text-sm ${t.textSecondary}`}>
                  Live branch directory synchronized from SKAVIA&apos;s published catalog.
                </p>
              </div>

              {liveBranches.length === 0 ? (
                <div className={`rounded-3xl border p-8 text-center ${t.railBorder} ${t.cardBg}`}>
                  <p className={`text-sm font-semibold ${t.textPrimary}`}>
                    No additional branches are currently published.
                  </p>
                </div>
              ) : (
                <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-5">
                  {liveBranches.map((branch) => {
                    const count = serviceCountByBranch[branch.code] ?? 0;
                    const detailHref =
                      branch.code === 'HOME'
                        ? '/branches/home'
                        : branch.code === 'TECH'
                          ? '/branches/technical'
                          : '/services-catalog';
                    return (
                      <article
                        key={branch.branch_id}
                        className={`rounded-3xl border p-6 flex flex-col justify-between space-y-4 ${t.railBorder} ${t.cardBg}`}
                      >
                        <div className="space-y-3">
                          <div className="flex items-center justify-between">
                            <div className="flex h-10 w-10 items-center justify-center rounded-xl bg-blue-500/10 text-blue-600 dark:text-blue-400">
                              <Building2 className="h-5 w-5" />
                            </div>
                            <span className="rounded-full bg-[var(--bg-surface-subtle)] px-2.5 py-1 font-mono-code text-xs font-bold uppercase">
                              {branch.code}
                            </span>
                          </div>
                          <h3 className={`font-heading text-base font-bold ${t.textPrimary}`}>
                            {branch.name}
                          </h3>
                          <p className={`text-xs leading-relaxed ${t.textSecondary}`}>
                            {branch.description || 'Active SKAVIA specialization branch.'}
                          </p>
                        </div>

                        <div className="pt-3 border-t border-[var(--border-subtle)] flex items-center justify-between">
                          <span className="text-xs font-mono-code text-[var(--text-muted)]">
                            {count} published {count === 1 ? 'service' : 'services'}
                          </span>
                          <Link
                            href={detailHref}
                            className="inline-flex items-center gap-1 text-xs font-semibold text-[var(--brand-primary)] hover:underline"
                          >
                            <span>View</span>
                            <ArrowRight className="h-3 w-3" />
                          </Link>
                        </div>
                      </article>
                    );
                  })}
                </div>
              )}
            </div>
          </section>
        </div>
      )}
    </PublicPageShell>
  );
}
