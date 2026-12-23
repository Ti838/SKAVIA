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
import { CinematicAtmosphereCanvas } from './CinematicAtmosphereCanvas';
import { CinematicStoryModal } from './CinematicStoryModal';
import { HeroAtmosphere } from './HeroAtmosphere';
import { SakugaButton, SakugaLink } from '@/components/sakuga';
import type { PublicLiveSnapshot } from '@/server/public/public-live-snapshot';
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
  stats,
  liveBranches = [],
}: {
  t: PublicThemeTokens;
  stats?: PublicLiveSnapshot['stats'];
  liveBranches?: DbBranchRow[];
}) {
  const [isStoryOpen, setIsStoryOpen] = useState(false);

  return (
    <section className="relative overflow-hidden pt-8 pb-16 sm:pt-12 sm:pb-24 transition-colors">
      {/* Seamless Multi-Layered Hero Atmosphere (Zero-Banding Full-Bleed Lighting & Precision Dot Grid) */}
      <HeroAtmosphere dark={theme.dark} variant="hero" />
      <CinematicAtmosphereCanvas dark={theme.dark} />

      <div className="relative z-10 max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 text-center">
        {/* Hero Headline */}
        <h1 className="font-heading font-extrabold text-4xl sm:text-6xl md:text-7xl tracking-tight leading-[1.08] max-w-5xl mx-auto text-slate-900 dark:text-white">
          Every Skilled Service.
          <span className="block mt-2 bg-gradient-to-r from-[#003399] via-[#3898EC] to-[#15E7CA] bg-clip-text text-transparent">
            One Accountable Platform.
          </span>
        </h1>

        {/* Subtitle */}
        <p className="mt-6 max-w-3xl mx-auto text-base sm:text-lg leading-relaxed text-slate-600 dark:text-slate-300">
          Submit a service request, follow its assignment and arrival status, and keep service and payment records together. Availability and final terms depend on the selected service and approved booking.
        </p>

        {/* Action CTAs */}
        <div className="mt-10 flex flex-wrap items-center justify-center gap-4">
          <SakugaLink
            href="/download"
            className="inline-flex items-center gap-2.5 rounded-full px-7 py-3.5 text-xs sm:text-sm font-semibold bg-[var(--brand-primary)] text-[var(--on-brand-primary)] hover:brightness-110 shadow-md transition-all active:scale-[0.98]"
          >
            <Smartphone className="h-4 w-4" />
            <span>Download Official Mobile App</span>
            <ArrowRight className="h-4 w-4" />
          </SakugaLink>

          <SakugaButton
            variant="ghost"
            onClick={() => setIsStoryOpen(true)}
            className="inline-flex items-center gap-2 rounded-full border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] bg-white/80 dark:bg-[var(--bg-surface-subtle)]/80 px-6 py-3.5 text-xs sm:text-sm font-medium text-neutral-800 dark:text-neutral-200 transition-all hover:border-neutral-400 dark:hover:border-neutral-600 backdrop-blur-md active:scale-[0.98]"
          >
            <span className="flex h-5 w-5 items-center justify-center rounded-full bg-blue-500/10 text-blue-600 dark:text-blue-400">
              <Play className="h-3 w-3 fill-current ml-0.5" />
            </span>
            <span>Watch How It Works</span>
          </SakugaButton>

          <SakugaLink
            href="/services-catalog"
            className="inline-flex items-center gap-2 rounded-full border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] bg-white/80 dark:bg-[var(--bg-surface-subtle)]/80 px-6 py-3.5 text-xs sm:text-sm font-medium text-neutral-800 dark:text-neutral-200 transition-all hover:border-neutral-400 dark:hover:border-neutral-600 backdrop-blur-md active:scale-[0.98]"
          >
            <span>Explore Services Catalog</span>
          </SakugaLink>
        </div>

        {/* Quick Branch Access Strip */}
        <div className="mt-12 pt-8 border-t border-[var(--border-subtle)]/60 dark:border-white/10 max-w-4xl mx-auto">
          <p className="text-[11px] font-mono uppercase tracking-wider text-neutral-400 dark:text-neutral-500 mb-4 font-semibold">
            {liveBranches.length ? 'Active service branches' : 'No active service branches published'}
          </p>
          <div className="flex flex-wrap items-center justify-center gap-2">
            {liveBranches.map((b) => (
              <Link
                key={b.branch_id}
                href={`/branches/${getBranchSlugForCode(b.code)}`}
                className="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-full text-xs font-medium border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] bg-white/70 dark:bg-[var(--bg-surface-subtle)]/70 text-neutral-700 dark:text-neutral-300 hover:text-neutral-950 dark:hover:text-white hover:border-neutral-400 dark:hover:border-neutral-600 transition-all backdrop-blur-xs"
              >
                <span className="font-mono text-[10px] font-bold text-[var(--brand-primary)] dark:text-[var(--brand-primary)]">
                  {b.code}
                </span>
                <span>{b.name}</span>
              </Link>
            ))}
          </div>
        </div>

        {/* Interactive Story Modal */}
        <CinematicStoryModal
          isOpen={isStoryOpen}
          onClose={() => setIsStoryOpen(false)}
          apkUrl="/download"
        />



        {/* Live Platform Trust Metric Strip */}
        <div className="mt-16 pt-8 border-t border-slate-200 dark:border-slate-800/80 grid grid-cols-2 lg:grid-cols-4 gap-6 text-center">
          <div className="space-y-1">
            <p className="font-heading font-extrabold text-2xl sm:text-3xl text-[var(--brand-primary)] dark:text-[var(--brand-primary)]">
              {stats?.branchesCount ?? 0} Active Branches
            </p>
            <p className="text-xs text-slate-500 dark:text-slate-400">
              {(stats?.servicesCount ?? 0) > 0
                ? `${stats?.servicesCount} Live Trade Packages`
                : 'No live services published'}
            </p>
          </div>
          <div className="space-y-1">
            <p className="font-heading font-extrabold text-2xl sm:text-3xl text-teal-600 dark:text-teal-400">
              In-app confirmation
            </p>
            <p className="text-xs text-slate-500 dark:text-slate-400">
              Where supported by the booking flow
            </p>
          </div>
          <div className="space-y-1">
            <p className="font-heading font-extrabold text-2xl sm:text-3xl text-amber-500 dark:text-amber-400">
              {stats?.workerSharePercent ?? 85}/{stats?.platformFeePercent ?? 15} default split
            </p>
            <p className="text-xs text-slate-500 dark:text-slate-400">
              {(stats?.completedJobsCount ?? 0) > 0
                ? `${stats?.completedJobsCount} completed services recorded`
                : 'No completed services recorded'}
            </p>
          </div>
          <div className="space-y-1">
            <p className="font-heading font-extrabold text-2xl sm:text-3xl text-indigo-600 dark:text-indigo-400">
              {stats?.verifiedSpecialistsCount ?? 0} Profile reviews
            </p>
            <p className="text-xs text-slate-500 dark:text-slate-400">
              Profiles with a recorded review status
            </p>
          </div>
        </div>
      </div>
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
          <p className="text-xs font-mono-code uppercase tracking-widest text-[var(--brand-primary)] dark:text-[var(--brand-primary)] font-bold mb-3">
            Active service branches
          </p>
          <h2 className="font-heading text-3xl sm:text-4xl lg:text-5xl font-extrabold tracking-tight text-slate-900 dark:text-white">
            {liveBranches.length} branches currently published
          </h2>
          <p className="mt-4 text-sm sm:text-base text-slate-600 dark:text-slate-300 leading-relaxed">
            Branch names, descriptions, and service counts below come from the active catalog configured for this site.
          </p>
        </div>

        {/* Live branch catalog */}
        <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-4 sm:gap-6">
          {liveBranches.length === 0 && (
            <p className="col-span-full rounded-2xl border border-slate-200 bg-white p-6 text-center text-sm text-slate-600 dark:border-slate-800 dark:bg-slate-950 dark:text-slate-300">
              No active branches are currently available in the service catalog.
            </p>
          )}
          {liveBranches.map((branch) => (
            <article key={branch.branch_id} className="rounded-3xl border border-slate-200 bg-white p-6 dark:border-slate-800 dark:bg-[#0B1120]">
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
                {branch.description || 'No description has been added for this branch.'}
              </p>
              <div className="mt-5 border-t border-slate-200 pt-3 dark:border-slate-800">
                <p className="text-[10px] font-mono-code uppercase tracking-wider text-slate-400">Published services</p>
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
      label: '1. Scoping Engine',
      title: 'Explain Your Requirement Once',
      desc: 'Describe the work and review available service information and price before confirming your request.',
      points: [
        'Zero haggling with unaccountable brokers',
        'Transparent price estimates prior to confirmation',
        'Request is associated with a service branch',
      ],
    },
    {
      id: 'assembly' as WorkflowTab,
      label: '2. Specialist Assignment',
      title: 'Profile Review & Specialist Assignment',
      desc: 'Specialist profiles and submitted information are reviewed through the admin workflow. Assignment and availability depend on the service and branch.',
      points: [
        'Review status is recorded on the specialist profile',
        'Assignment status is shown in the service workflow',
        'Arrival information is available when provided by the app',
      ],
    },
    {
      id: 'delivery' as WorkflowTab,
      label: '3. Confirmation & Settlement',
      title: 'Arrival Confirmation & Settlement Records',
      desc: 'Some booking flows use an in-app confirmation code. Payment state is read from the configured provider and finance records; follow the status shown for your booking.',
      points: [
        'A confirmation event is recorded in the service workflow',
        'The current default is 15% platform / 85% specialist / 0% broker; an approved rule may change the rate for a new booking',
        'Payment and completion records are associated with the booking',
      ],
    },
  ];

  const currentTab = tabs.find((t) => t.id === activeTab) ?? tabs[0]!;

  return (
    <section id="how-it-works" className="py-16 sm:py-24 border-b border-slate-200 dark:border-slate-800 transition-colors scroll-mt-20">
      <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 space-y-12">
        <div className="text-center max-w-3xl mx-auto space-y-4">
          <p className="text-xs font-mono-code uppercase tracking-widest text-[var(--brand-primary)] dark:text-[var(--brand-primary)] font-bold">
            End-to-End Operational Lifecycle
          </p>
          <h2 className="font-heading text-3xl sm:text-4xl lg:text-5xl font-extrabold tracking-tight text-slate-900 dark:text-white">
            How the SKAVIA service workflow works
          </h2>
          <p className="text-sm sm:text-base text-slate-600 dark:text-slate-300 leading-relaxed">
            Follow the request, assignment, confirmation, and payment information recorded for each booking.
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
        <div className="max-w-4xl mx-auto rounded-3xl border border-slate-200 dark:border-slate-800 bg-white dark:bg-[#0B1120] p-8 sm:p-12 shadow-xl space-y-6">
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
          <p className="text-xs font-mono-code uppercase tracking-widest text-[var(--brand-primary)] dark:text-[var(--brand-primary)] font-bold">
            Tailored Operational Engagement
          </p>
          <h2 className={`font-heading text-3xl sm:text-4xl lg:text-5xl font-extrabold tracking-tight ${t.textPrimary}`}>
            Built for Residents &amp; Commercial Enterprises
          </h2>
          <p className={`text-sm sm:text-base ${t.textSecondary} leading-relaxed`}>
            Whether booking an urgent doorstep AC repair or negotiating a multi-site facility maintenance contract, SKAVIA provides structured accountability.
          </p>
        </div>

        <div className="grid grid-cols-1 lg:grid-cols-2 gap-8">
          {/* Residential Card */}
          <div className={`rounded-3xl border ${t.railBorder} ${t.cardBg} p-8 sm:p-10 space-y-6 shadow-xl`}>
            <div className="flex items-center gap-3">
              <div className="p-3 rounded-2xl bg-blue-500/10 text-blue-600 dark:text-blue-400">
                <Home className="h-6 w-6" />
              </div>
              <div>
                <span className="text-[11px] font-mono-code uppercase tracking-wider text-slate-400 font-bold">
                  Consumer Experience
                </span>
                <h3 className="text-xl sm:text-2xl font-bold text-slate-900 dark:text-white">
                  Individual Residential Services
                </h3>
              </div>
            </div>

            <p className="text-xs sm:text-sm text-slate-600 dark:text-slate-300 leading-relaxed">
              Browse the active catalog and submit a service request. Assignment availability, timing, and terms are confirmed for each booking.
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
                <span>Download Client Mobile App</span>
                <ArrowRight className="h-4 w-4" />
              </Link>
            </div>
          </div>

          {/* Commercial Enterprise Card (ServiceTitan style) */}
          <div className="rounded-3xl border border-purple-200 dark:border-purple-900/40 bg-white dark:bg-[#0B1120] p-8 sm:p-10 space-y-6 shadow-xl">
            <div className="flex items-center gap-3">
              <div className="p-3 rounded-2xl bg-purple-500/10 text-purple-600 dark:text-purple-400">
                <Building2 className="h-6 w-6" />
              </div>
              <div>
                <span className="text-[11px] font-mono-code uppercase tracking-wider text-purple-500 font-bold">
                  B2B &amp; Corporate
                </span>
                <h3 className="text-xl sm:text-2xl font-bold text-slate-900 dark:text-white">
                  Commercial Service Requests
                </h3>
              </div>
            </div>

            <p className="text-xs sm:text-sm text-slate-600 dark:text-slate-300 leading-relaxed">
              Contact SKAVIA with a commercial project scope. Staffing, locations, milestones, availability, and payment terms must be agreed for each project.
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
