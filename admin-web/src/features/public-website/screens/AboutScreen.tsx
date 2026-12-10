'use client';

import Image from 'next/image';
import Link from 'next/link';
import {
  ArrowRight,
  BadgeCheck,
  Building2,
  ExternalLink,
  KeyRound,
  Lock,
  Phone,
  ShieldCheck,
  Smartphone,
} from 'lucide-react';
import { HeroAtmosphere } from '../components/HeroAtmosphere';
import { PublicPageShell } from '../components/PublicPageShell';
import { SakugaLink } from '@/components/sakuga';
import { SKAVIA_SUPPORT_PHONE_DISPLAY, SKAVIA_SUPPORT_PHONE_TEL } from '@/lib/public-contact';
import type { DbBranchRow } from '../services-catalog-data';

export function AboutScreen({ liveBranches = [] }: { liveBranches?: DbBranchRow[] }) {
  return (
    <PublicPageShell>
      {(t) => (
        <div className="space-y-20 pb-16 sm:pb-24">
          {/* Hero Section */}
          <section className="relative px-4 sm:px-6 lg:px-8 pt-6 pb-12 sm:pt-8 sm:pb-16 overflow-hidden">
            <HeroAtmosphere dark={t.dark} variant="subpage" />

            <div className="max-w-4xl mx-auto text-center space-y-4 relative z-10">
              <h1 className="font-heading font-extrabold text-3xl sm:text-5xl lg:text-6xl tracking-tight text-neutral-900 dark:text-white">
                Explain Your Requirement.
                <span className="block mt-1 sm:mt-2 bg-gradient-to-r from-[#003399] via-[#3898EC] to-[#15E7CA] bg-clip-text text-transparent">
                  SKAVIA helps coordinate service requests.
                </span>
              </h1>

              <p className="mt-4 text-base sm:text-lg leading-relaxed max-w-2xl mx-auto text-neutral-600 dark:text-neutral-400">
                SKAVIA is not an unvetted gig marketplace or broker directory. We are Bangladesh&apos;s single accountable service enterprise, executing complex trade solutions through 8 internal specialization branches.
              </p>

              <div className="pt-2 flex flex-wrap items-center justify-center gap-4">
                <SakugaLink
                  href="/download"
                  className="inline-flex items-center gap-2 px-6 py-3 rounded-full text-xs sm:text-sm font-semibold text-white shadow-lg shadow-blue-900/25 bg-gradient-to-r from-[#003399] to-[#1D4ED8] hover:from-[#002266] hover:to-[#1e40af] transition-all active:scale-[0.98]"
                >
                  <Smartphone className="h-4 w-4" />
                  <span>Download Mobile App</span>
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
                  <span>Explore Services Catalog</span>
                </SakugaLink>
              </div>
            </div>
          </section>

          {/* Core Philosophy: Single Accountability vs Broken Marketplaces */}
          <section className="px-4 sm:px-6 lg:px-8">
            <div className="max-w-6xl mx-auto">
              <div
                className={`rounded-3xl border p-8 sm:p-12 space-y-8 ${t.railBorder} ${t.cardBg} backdrop-blur-md shadow-xl`}
              >
                <div className="max-w-2xl space-y-3">
                  <span className="text-xs font-mono-code uppercase tracking-wider text-[#3898EC] font-semibold">
                    ARCHITECTURAL ADVANTAGE
                  </span>
                  <h2 className={`text-2xl sm:text-3xl font-extrabold ${t.textPrimary}`}>
                    Ending Unaccountable Broker Systems With Single Enterprise Accountability
                  </h2>
                  <p className={`text-sm sm:text-base leading-relaxed ${t.textSecondary}`}>
                    Open directory websites wash their hands of operational failure by claiming to merely be matching intermediaries. SKAVIA takes end-to-end legal, operational, and financial responsibility for every service delivered.
                  </p>
                </div>

                <div className="grid grid-cols-1 md:grid-cols-2 gap-6 pt-4">
                  <div
                    className={`rounded-2xl border p-6 space-y-4 ${
                      t.dark ? 'border-rose-900/30 bg-rose-950/10' : 'border-rose-200 bg-rose-50/50'
                    }`}
                  >
                    <div className="flex items-center gap-2 text-rose-500 font-bold text-sm font-mono-code">
                      <span>✕</span>
                      <span>Traditional Gig Marketplaces</span>
                    </div>
                    <ul className={`space-y-2.5 text-xs sm:text-sm leading-relaxed ${t.textSecondary}`}>
                      <li className="flex items-start gap-2">
                        <span className="text-rose-500 shrink-0">•</span>
                        <span>Service details and provider availability may be difficult to compare.</span>
                      </li>
                      <li className="flex items-start gap-2">
                        <span className="text-rose-500 shrink-0">•</span>
                        <span>Scope and final pricing should be confirmed before work starts.</span>
                      </li>
                      <li className="flex items-start gap-2">
                        <span className="text-rose-500 shrink-0">•</span>
                        <span>Support and responsibility depend on the applicable service terms.</span>
                      </li>
                      <li className="flex items-start gap-2">
                        <span className="text-rose-500 shrink-0">•</span>
                        <span>Commission rates should be disclosed for each booking.</span>
                      </li>
                    </ul>
                  </div>

                  <div
                    className={`rounded-2xl border p-6 space-y-4 ${
                      t.dark ? 'border-emerald-900/30 bg-emerald-950/10' : 'border-emerald-200 bg-emerald-50/50'
                    }`}
                  >
                    <div className="flex items-center gap-2 text-emerald-500 font-bold text-sm font-mono-code">
                      <span>✓</span>
                      <span>The SKAVIA Standard</span>
                    </div>
                    <ul className={`space-y-2.5 text-xs sm:text-sm leading-relaxed ${t.textSecondary}`}>
                      <li className="flex items-start gap-2">
                        <span className="text-emerald-500 shrink-0">•</span>
                        <span>Specialist profiles and submitted documents are reviewed through the admin workflow.</span>
                      </li>
                      <li className="flex items-start gap-2">
                        <span className="text-emerald-500 shrink-0">•</span>
                        <span>An in-app confirmation flow records the supported arrival or completion step.</span>
                      </li>
                      <li className="flex items-start gap-2">
                        <span className="text-emerald-500 shrink-0">•</span>
                        <span>Online payment status is verified server-side through the configured payment gateway.</span>
                      </li>
                      <li className="flex items-start gap-2">
                        <span className="text-emerald-500 shrink-0">•</span>
                        <span>The current default split is 85% specialist / 15% platform / 0% broker; an approved rule can change it for new bookings.</span>
                      </li>
                    </ul>
                  </div>
                </div>
              </div>
            </div>
          </section>

          {/* 4 Pillars of Trust */}
          <section className="px-4 sm:px-6 lg:px-8">
            <div className="max-w-6xl mx-auto space-y-8">
              <div className="text-center max-w-2xl mx-auto space-y-3">
                <span className="text-xs font-mono-code uppercase tracking-wider text-[#15E7CA] font-semibold">
                  FOUR PILLARS OF INTEGRITY
                </span>
                <h2 className={`text-2xl sm:text-3xl font-extrabold ${t.textPrimary}`}>
                  Where Trust Meets Engineering Discipline
                </h2>
              </div>

              <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-6">
                <div className={`rounded-2xl border p-6 space-y-3 ${t.railBorder} ${t.cardBg}`}>
                  <div className="p-3 rounded-xl bg-blue-500/10 text-[#3898EC] w-fit">
                    <ShieldCheck className="h-6 w-6" />
                  </div>
                  <h3 className={`font-bold text-base ${t.textPrimary}`}>
                    Profile and document review
                  </h3>
                  <p className={`text-xs leading-relaxed ${t.textSecondary}`}>
                    Review status reflects information submitted to SKAVIA. The platform does not claim government biometric identity verification here.
                  </p>
                </div>

                <div className={`rounded-2xl border p-6 space-y-3 ${t.railBorder} ${t.cardBg}`}>
                  <div className="p-3 rounded-xl bg-teal-500/10 text-teal-400 w-fit">
                    <KeyRound className="h-6 w-6" />
                  </div>
                  <h3 className={`font-bold text-base ${t.textPrimary}`}>
                    Booking confirmation code
                  </h3>
                  <p className={`text-xs leading-relaxed ${t.textSecondary}`}>
                    The code records the supported arrival or completion step in a booking. It is not a guarantee of service quality or physical presence.
                  </p>
                </div>

                <div className={`rounded-2xl border p-6 space-y-3 ${t.railBorder} ${t.cardBg}`}>
                  <div className="p-3 rounded-xl bg-amber-500/10 text-amber-400 w-fit">
                    <Lock className="h-6 w-6" />
                  </div>
                  <h3 className={`font-bold text-base ${t.textPrimary}`}>
                    Commission and settlement records
                  </h3>
                  <p className={`text-xs leading-relaxed ${t.textSecondary}`}>
                    The approved commission rate is saved for a booking. Payout requests use Finance review and the configured settlement process.
                  </p>
                </div>

                <div className={`rounded-2xl border p-6 space-y-3 ${t.railBorder} ${t.cardBg}`}>
                  <div className="p-3 rounded-xl bg-indigo-500/10 text-indigo-400 w-fit">
                    <BadgeCheck className="h-6 w-6" />
                  </div>
                  <h3 className={`font-bold text-base ${t.textPrimary}`}>
                    Support and disputes
                  </h3>
                  <p className={`text-xs leading-relaxed ${t.textSecondary}`}>
                    Use the in-app support flow or call SKAVIA at 01779976858. The team reviews reports under the applicable service terms.
                  </p>
                </div>
              </div>
            </div>
          </section>

          {/* Specialization Branches Overview */}
          <section className="px-4 sm:px-6 lg:px-8">
            <div className="max-w-6xl mx-auto space-y-8">
              <div className="flex flex-col sm:flex-row sm:items-end justify-between gap-4">
                <div className="space-y-2">
                  <span className="text-xs font-mono-code uppercase tracking-wider text-[#3898EC] font-semibold">
                    {liveBranches.length} ACTIVE SERVICE BRANCHES
                  </span>
                  <h2 className={`text-2xl sm:text-3xl font-extrabold ${t.textPrimary}`}>
                    Tailored Specialization Across Bangladesh
                  </h2>
                </div>

                <Link
                  href="/services-catalog"
                  className="inline-flex items-center gap-1.5 text-xs font-semibold text-[var(--brand-primary)] dark:text-[var(--brand-primary)] hover:underline w-fit"
                >
                  <span>View Full Catalog</span>
                  <ArrowRight className="h-3.5 w-3.5" />
                </Link>
              </div>

              <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
                {liveBranches.length === 0 ? (
                  <p className="col-span-full text-sm text-slate-500">No active service branches are currently published.</p>
                ) : liveBranches.map((branch) => (
                    <div
                      key={branch.branch_id}
                      className={`rounded-2xl border p-5 space-y-3 transition-all hover:border-[#15E7CA]/40 ${t.railBorder} ${t.cardBg}`}
                    >
                      <div className="flex h-10 w-10 items-center justify-center rounded-xl bg-blue-500/10 text-blue-600 dark:text-blue-300">
                        <Building2 className="h-5 w-5" />
                      </div>
                      <div>
                        <span className="text-[10px] font-mono-code font-bold uppercase tracking-wider text-slate-400">
                          {branch.code}
                        </span>
                        <h3 className={`font-bold text-sm ${t.textPrimary}`}>{branch.name}</h3>
                      </div>
                      <p className={`text-xs leading-relaxed ${t.textSecondary}`}>{branch.description || 'No description has been added for this branch.'}</p>
                    </div>
                  ))}
              </div>
            </div>
          </section>

          {/* Headquarters & Central Operations */}
          <section className="px-4 sm:px-6 lg:px-8">
            <div className="max-w-6xl mx-auto">
              <div
                className={`rounded-3xl border p-8 sm:p-10 flex flex-col md:flex-row items-start md:items-center justify-between gap-6 ${t.railBorder} ${t.cardBg}`}
              >
                <div className="space-y-3 max-w-xl">
                  <div className="inline-flex items-center gap-2 text-xs font-mono-code text-teal-400">
                    <Phone className="h-4 w-4" />
                    <span>SKAVIA SUPPORT</span>
                  </div>
                  <h3 className={`text-xl sm:text-2xl font-bold ${t.textPrimary}`}>
                    {SKAVIA_SUPPORT_PHONE_DISPLAY}
                  </h3>
                  <p className={`text-xs sm:text-sm leading-relaxed ${t.textSecondary}`}>
                    Call the published support line or submit an inquiry through the website. Response times depend on operating capacity.
                  </p>
                </div>

                <div className="flex flex-col sm:flex-row items-center gap-3 shrink-0 w-full sm:w-auto">
                  <a
                    href={`tel:${SKAVIA_SUPPORT_PHONE_TEL}`}
                    className="w-full sm:w-auto inline-flex items-center justify-center gap-2 px-5 py-2.5 rounded-xl bg-[var(--brand-primary)] text-[var(--on-brand-primary)] text-xs font-semibold shadow-md transition hover:brightness-110"
                  >
                    <Phone className="h-4 w-4" />
                    <span>Call SKAVIA</span>
                  </a>
                  <Link
                    href="/contact"
                    className="w-full sm:w-auto inline-flex items-center justify-center gap-2 px-5 py-2.5 rounded-xl border border-slate-300 dark:border-slate-700 hover:bg-slate-100 dark:hover:bg-slate-800 text-xs font-semibold transition"
                    style={{ color: 'var(--text-primary)' }}
                  >
                    <span>Contact Operations Desk</span>
                  </Link>

                  <Link
                    href="/download"
                    className="w-full sm:w-auto inline-flex items-center justify-center gap-2 px-5 py-2.5 rounded-xl bg-[var(--brand-primary)] hover:brightness-110 text-[var(--on-brand-primary)] text-xs font-semibold shadow-md transition"
                  >
                    <Smartphone className="h-4 w-4" />
                    <span>Get Mobile App</span>
                  </Link>
                </div>
              </div>
            </div>
          </section>

          {/* Parent Technology House: BITA STUDIO */}
          <section className="px-4 sm:px-6 lg:px-8">
            <div className="max-w-6xl mx-auto">
              <div
                className={`rounded-3xl border p-8 sm:p-10 flex flex-col md:flex-row items-start md:items-center justify-between gap-6 ${t.railBorder} ${t.cardBg}`}
              >
                <div className="flex flex-col sm:flex-row items-start sm:items-center gap-5">
                  <div className="h-16 w-16 sm:h-20 sm:w-20 rounded-2xl bg-neutral-100 dark:bg-[var(--bg-surface-subtle)] border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] flex items-center justify-center p-2 shrink-0 shadow-sm">
                    <Image
                      src="/images/bita-studio-logo.png"
                      alt="BITA STUDIO"
                      width={80}
                      height={80}
                      className="h-full w-full object-contain"
                    />
                  </div>
                  <div className="space-y-1.5 max-w-xl">
                    <div className="inline-flex items-center gap-2 text-xs font-mono-code text-blue-500 font-semibold">
                      <span>PARENT TECHNOLOGY ORGANIZATION</span>
                    </div>
                    <h3 className={`text-xl sm:text-2xl font-bold ${t.textPrimary}`}>
                      A Product of BITA STUDIO
                    </h3>
                    <p className={`text-xs sm:text-sm leading-relaxed ${t.textSecondary}`}>
                      SKAVIA is designed, engineered, and governed under BITA STUDIO — Building Ideas. Engineering the Future. Focused on scalable cloud ecosystems, mission-critical mobile infrastructure, and on-demand workforce automation.
                    </p>
                  </div>
                </div>

                <div className="shrink-0 w-full md:w-auto">
                  <a
                    href="https://bita-studio.vercel.app/"
                    target="_blank"
                    rel="noopener noreferrer"
                    className="w-full md:w-auto inline-flex items-center justify-center gap-2 px-5 py-2.5 rounded-xl border border-blue-500/30 hover:border-blue-500 bg-blue-50/50 dark:bg-blue-950/30 hover:bg-blue-100 dark:hover:bg-blue-900/40 text-blue-600 dark:text-blue-300 text-xs font-semibold shadow-xs transition"
                  >
                    <span>Visit BITA STUDIO</span>
                    <ExternalLink className="h-3.5 w-3.5" />
                  </a>
                </div>
              </div>
            </div>
          </section>
        </div>
      )}
    </PublicPageShell>
  );
}
