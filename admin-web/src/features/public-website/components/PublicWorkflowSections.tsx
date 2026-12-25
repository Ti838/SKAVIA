'use client';

import { useState } from 'react';
import Link from 'next/link';
import {
  ArrowRight,
  Building2,
  CheckCircle2,
  Home,
  Play,
  Smartphone,
} from 'lucide-react';
import { CinematicStoryModal } from './CinematicStoryModal';
import { HeroAtmosphere } from './HeroAtmosphere';
import { SakugaLink } from '@/components/sakuga';
import type { DbBranchRow, PublicServiceDetail } from '../data/services-catalog-data';
import { getBranchSlugForCode } from '../data/branch-landing-data';
import {
  getBusinessHighlights,
  getIndividualHighlights,
  type PublicThemeTokens,
  type WorkflowTab,
} from '../data/public-site-data';

export function HeroSection({
  t: theme,
  liveBranches = [],
}: {
  t: PublicThemeTokens;
  liveBranches?: DbBranchRow[];
}) {
  const [isStoryOpen, setIsStoryOpen] = useState(false);
  const hasBranches = liveBranches.length > 0;

  return (
    <section className="relative py-14 sm:py-20 lg:py-24">
      <HeroAtmosphere dark={theme.dark} variant="hero" />

      <div className="relative z-10 mx-auto grid max-w-7xl items-center gap-12 px-4 sm:px-6 lg:grid-cols-12 lg:gap-16 lg:px-8">
        <div className={hasBranches ? 'lg:col-span-7' : 'lg:col-span-9'}>
          <h1 className="font-heading text-4xl font-bold leading-[1.1] tracking-tight text-[var(--text-primary)] sm:text-5xl lg:text-6xl">
            Skilled help for your home and business.
          </h1>
          <p className="mt-6 max-w-xl text-base leading-relaxed text-[var(--text-secondary)] sm:text-lg">
            Tell us what you need, agree the price before work starts, and follow the job from request to completion in the SKAVIA app.
          </p>

          <div className="mt-8 flex flex-col gap-3 sm:flex-row">
            <SakugaLink
              href="/download"
              className="inline-flex min-h-12 items-center justify-center gap-2 rounded-xl bg-[var(--brand-primary)] px-6 text-sm font-semibold text-[var(--on-brand-primary)] hover:brightness-110"
            >
              <Smartphone className="h-4 w-4" aria-hidden="true" />
              Get the app
            </SakugaLink>
            <SakugaLink
              href="/services-catalog"
              className="inline-flex min-h-12 items-center justify-center rounded-xl border border-[var(--border-strong)] bg-[var(--bg-surface)] px-6 text-sm font-semibold text-[var(--text-primary)] hover:bg-[var(--bg-surface-subtle)]"
            >
              Browse services
            </SakugaLink>
          </div>

          <button
            type="button"
            onClick={() => setIsStoryOpen(true)}
            className="mt-4 inline-flex min-h-11 items-center gap-2 text-sm font-semibold text-[var(--brand-primary)] hover:underline"
          >
            <Play className="h-4 w-4 fill-current" aria-hidden="true" />
            Watch how it works
          </button>
        </div>

        {hasBranches && (
          <nav aria-label="Service branches" className="lg:col-span-5">
            <h2 className="text-lg font-semibold text-[var(--text-primary)]">What do you need done?</h2>
            <ul className="mt-4 grid overflow-hidden rounded-2xl border border-[var(--border-subtle)] sm:grid-cols-2 lg:grid-cols-1">
              {liveBranches.map((branch) => (
                <li key={branch.branch_id} className="-mb-px border-b border-[var(--border-subtle)]">
                  <Link
                    href={`/branches/${getBranchSlugForCode(branch.code)}`}
                    className="group flex min-h-12 items-center justify-between gap-3 bg-[var(--bg-surface)] px-4 py-3 text-sm font-medium text-[var(--text-primary)] hover:bg-[var(--bg-surface-subtle)]"
                  >
                    {branch.name.replace(/^SKAVIA\s+/i, '')}
                    <ArrowRight
                      className="h-4 w-4 shrink-0 text-[var(--text-muted)] group-hover:text-[var(--brand-primary)]"
                      aria-hidden="true"
                    />
                  </Link>
                </li>
              ))}
            </ul>
          </nav>
        )}
      </div>

      <CinematicStoryModal
        isOpen={isStoryOpen}
        onClose={() => setIsStoryOpen(false)}
        apkUrl="/download"
      />
    </section>
  );
}

export function BranchesSection({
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

  return (
    <section id="branches" className="py-16 sm:py-24 border-t border-b border-slate-200 dark:border-slate-800 bg-slate-50/60 dark:bg-[#070A11] transition-colors scroll-mt-20">
      <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
        <div className="text-center max-w-3xl mx-auto mb-12 sm:mb-16">
          <p className="text-xs font-medium text-[var(--brand-primary)] dark:text-[var(--brand-primary)] font-bold mb-3">
            What we do
          </p>
          <h2 className="font-heading text-3xl sm:text-4xl lg:text-5xl font-extrabold tracking-tight text-slate-900 dark:text-white">
            Services by branch
          </h2>
          <p className="mt-4 text-sm sm:text-base text-slate-600 dark:text-slate-300 leading-relaxed">
            Each branch covers one type of work. Pick the one that fits your job.
          </p>
        </div>

        {/* Live branch catalog */}
        <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-4 sm:gap-6">
          {liveBranches.length === 0 && (
            <p className="col-span-full rounded-2xl border border-slate-200 bg-white p-6 text-center text-sm text-slate-600 dark:border-slate-800 dark:bg-slate-950 dark:text-slate-300">
              Our service branches will be listed here soon.
            </p>
          )}
          {liveBranches.map((branch) => (
            <article key={branch.branch_id} className="rounded-2xl border border-slate-200 bg-white p-6 dark:border-slate-800 dark:bg-[#0B1120]">
              <div className="flex items-center justify-between">
                <div className="flex h-11 w-11 items-center justify-center rounded-2xl bg-blue-500/10 text-blue-600 dark:text-blue-300">
                  <Building2 className="h-6 w-6" />
                </div>
                <span className="rounded-full bg-slate-100 px-2.5 py-1 font-mono-code text-xs font-bold uppercase text-slate-700 dark:bg-slate-800 dark:text-slate-200">
                  {branch.code}
                </span>
              </div>
              <h3 className="mt-4 font-heading text-lg font-bold text-slate-900 dark:text-white">{branch.name}</h3>
              <p className="mt-2 min-h-10 text-xs leading-relaxed text-slate-600 dark:text-slate-300">
                {branch.description || 'Contact us to learn more about this branch.'}
              </p>
              <div className="mt-5 border-t border-slate-200 pt-3 dark:border-slate-800">
                <p className="text-[10px] font-medium text-slate-400">Published services</p>
                <p className="mt-1 text-sm font-semibold text-slate-800 dark:text-slate-100">
                  {serviceCountByBranch[branch.code] ?? 0}
                </p>
                <Link href="/services-catalog" className="mt-3 inline-flex items-center gap-1 text-xs font-semibold text-[var(--brand-primary)] hover:underline">
                  Browse services <ArrowRight className="h-3 w-3" />
                </Link>
              </div>
            </article>
          ))}
        </div>
      </div>
    </section>
  );
}

export function WorkflowSection({
  activeTab,
  onSelectTab,
}: {
  t: PublicThemeTokens;
  activeTab: WorkflowTab;
  onSelectTab: (tab: WorkflowTab) => void;
}) {
  const tabs = [
    {
      id: 'requirement' as WorkflowTab,
      label: '1. Request',
      title: 'Tell us what you need',
      desc: 'Describe the job, and add your location and preferred time.',
      points: [
        'No calling around',
        'See an estimate when one is available',
        'Goes to the right service branch',
      ],
    },
    {
      id: 'assembly' as WorkflowTab,
      label: '2. Match',
      title: 'Get matched with a specialist',
      desc: 'Look at the specialist’s profile and agree the price in chat before work starts.',
      points: [
        'See the specialist’s profile',
        'Agree the price in chat',
        'Choose a time that suits you',
      ],
    },
    {
      id: 'delivery' as WorkflowTab,
      label: '3. Finish and pay',
      title: 'Confirm the work and pay',
      desc: 'Check the finished work, then share your completion code. That releases the payment.',
      points: [
        'You decide when the job is done',
        'Specialists normally receive 85%, SKAVIA 15%',
        'Your payment record stays in the app',
      ],
    },
  ];

  const currentTab = tabs.find((t) => t.id === activeTab) ?? tabs[0]!;

  return (
    <section id="how-it-works" className="py-16 sm:py-24 border-b border-slate-200 dark:border-slate-800 transition-colors scroll-mt-20">
      <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 space-y-12">
        <div className="text-center max-w-3xl mx-auto space-y-4">
          <p className="text-xs font-medium text-[var(--brand-primary)] dark:text-[var(--brand-primary)] font-bold">
            How it works
          </p>
          <h2 className="font-heading text-3xl sm:text-4xl lg:text-5xl font-extrabold tracking-tight text-slate-900 dark:text-white">
            From request to finished job
          </h2>
          <p className="text-sm sm:text-base text-slate-600 dark:text-slate-300 leading-relaxed">
            Three steps, all tracked in the app.
          </p>
        </div>

        {/* Tab Buttons */}
        <div className="flex justify-center">
          <div className="inline-flex p-1.5 rounded-2xl border border-slate-200 dark:border-slate-800 bg-slate-100 dark:bg-[var(--bg-surface-subtle)]/60 gap-2">
            {tabs.map((tab) => (
              <button
                key={tab.id}
                type="button"
                onClick={() => onSelectTab(tab.id)}
                className={`px-4 py-2 rounded-xl text-xs sm:text-sm font-semibold transition-all ${
                  activeTab === tab.id
                    ? 'bg-[var(--brand-primary)] text-[var(--on-brand-primary)] shadow-md'
                    : 'text-slate-600 dark:text-slate-400 hover:text-slate-900 dark:hover:text-white'
                }`}
              >
                {tab.label}
              </button>
            ))}
          </div>
        </div>

        {/* Active Tab Card */}
        <div className="max-w-4xl mx-auto rounded-2xl border border-slate-200 dark:border-slate-800 bg-white dark:bg-[#0B1120] p-8 sm:p-12 shadow-sm space-y-6">
          <h3 className="text-2xl sm:text-3xl font-extrabold text-slate-900 dark:text-white">
            {currentTab.title}
          </h3>
          <p className="text-sm sm:text-base text-slate-600 dark:text-slate-300 leading-relaxed">
            {currentTab.desc}
          </p>

          <div className="grid grid-cols-1 sm:grid-cols-3 gap-4 pt-4 border-t border-slate-200 dark:border-slate-800">
            {currentTab.points.map((pt, i) => (
              <div key={i} className="flex items-start gap-2.5 text-xs text-slate-700 dark:text-slate-300">
                <CheckCircle2 className="h-4 w-4 text-teal-500 shrink-0 mt-0.5" />
                <span>{pt}</span>
              </div>
            ))}
          </div>
        </div>
      </div>
    </section>
  );
}

export function SolutionsSection({ t }: { t: PublicThemeTokens }) {
  const individualHighlights = getIndividualHighlights(false);
  const businessHighlights = getBusinessHighlights(false);

  return (
    <section id="solutions" className={`py-16 sm:py-24 border-b ${t.railBorder} bg-slate-50/50 dark:bg-[#070A11] transition-colors scroll-mt-20`}>
      <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 space-y-12">
        <div className="text-center max-w-3xl mx-auto space-y-4">
          <p className="text-xs font-medium text-[var(--brand-primary)] dark:text-[var(--brand-primary)] font-bold">
            Who we help
          </p>
          <h2 className={`font-heading text-3xl sm:text-4xl lg:text-5xl font-extrabold tracking-tight ${t.textPrimary}`}>
            For homes and businesses
          </h2>
          <p className={`text-sm sm:text-base ${t.textSecondary} leading-relaxed`}>
            Book a single repair, or plan a larger project across several sites.
          </p>
        </div>

        <div className="grid grid-cols-1 lg:grid-cols-2 gap-8">
          {/* Residential Card */}
          <div className={`rounded-2xl border ${t.railBorder} ${t.cardBg} p-8 sm:p-10 space-y-6 shadow-sm`}>
            <div className="flex items-center gap-3">
              <div className="p-3 rounded-2xl bg-blue-500/10 text-blue-600 dark:text-blue-400">
                <Home className="h-6 w-6" />
              </div>
              <div>
                <span className="text-[11px] font-medium text-slate-400 font-bold">
                  For homes
                </span>
                <h3 className="text-xl sm:text-2xl font-bold text-slate-900 dark:text-white">
                  Home services
                </h3>
              </div>
            </div>

            <p className="text-xs sm:text-sm text-slate-600 dark:text-slate-300 leading-relaxed">
              Repairs, cleaning and maintenance for your home.
            </p>

            <ul className="space-y-2.5 text-xs">
              {individualHighlights.map((h, i) => (
                <li key={i} className="flex items-start gap-2.5 text-slate-700 dark:text-slate-300">
                  <CheckCircle2 className="h-4 w-4 text-teal-500 shrink-0 mt-0.5" />
                  <span>{h}</span>
                </li>
              ))}
            </ul>

            <div className="pt-4 border-t border-slate-200 dark:border-slate-800">
              <Link
                href="/download"
                className="inline-flex items-center gap-2 text-xs font-bold text-[var(--brand-primary)] dark:text-[var(--brand-primary)] hover:underline"
              >
                <span>Get the app</span>
                <ArrowRight className="h-4 w-4" />
              </Link>
            </div>
          </div>

          {/* Commercial Enterprise Card (ServiceTitan style) */}
          <div className="rounded-2xl border border-purple-200 dark:border-purple-900/40 bg-white dark:bg-[#0B1120] p-8 sm:p-10 space-y-6 shadow-sm">
            <div className="flex items-center gap-3">
              <div className="p-3 rounded-2xl bg-purple-500/10 text-purple-600 dark:text-purple-400">
                <Building2 className="h-6 w-6" />
              </div>
              <div>
                <span className="text-[11px] font-medium text-purple-500 font-bold">
                  For businesses
                </span>
                <h3 className="text-xl sm:text-2xl font-bold text-slate-900 dark:text-white">
                  Business projects
                </h3>
              </div>
            </div>

            <p className="text-xs sm:text-sm text-slate-600 dark:text-slate-300 leading-relaxed">
              Maintenance, fit-outs and larger projects for your business.
            </p>

            <ul className="space-y-2.5 text-xs">
              {businessHighlights.map((h, i) => (
                <li key={i} className="flex items-start gap-2.5 text-slate-700 dark:text-slate-300">
                  <CheckCircle2 className="h-4 w-4 text-purple-500 shrink-0 mt-0.5" />
                  <span>{h}</span>
                </li>
              ))}
            </ul>

            <div className="pt-4 border-t border-slate-200 dark:border-slate-800">
              <Link
                href="/business"
                className="inline-flex items-center gap-2 text-xs font-bold text-purple-600 dark:text-purple-400 hover:underline"
              >
                <span>Discuss a commercial project</span>
                <ArrowRight className="h-4 w-4" />
              </Link>
            </div>
          </div>
        </div>
      </div>
    </section>
  );
}
