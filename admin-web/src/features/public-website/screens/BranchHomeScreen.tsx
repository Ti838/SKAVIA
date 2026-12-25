'use client';

import Link from 'next/link';
import {
  ArrowRight,
  KeyRound,
  ShieldCheck,
  Smartphone,
  Sparkles,
} from 'lucide-react';
import { HeroAtmosphere } from '../components/HeroAtmosphere';
import { PublicPageShell } from '../components/PublicPageShell';
import { SakugaLink } from '@/components/sakuga';
import { PUBLIC_SERVICES, type PublicServiceDetail } from '../data/services-catalog-data';

export function BranchHomeScreen({
  services = PUBLIC_SERVICES,
}: {
  services?: PublicServiceDetail[];
}) {
  const homeServices = services.filter((s) => s.branchCode === 'HOME');

  return (
    <PublicPageShell>
      {(t) => (
        <div className="space-y-16 pb-16 sm:pb-24">
          {/* Hero */}
          <section className="relative px-4 sm:px-6 lg:px-8 py-16 sm:py-20 overflow-hidden">
            <HeroAtmosphere dark={t.dark} variant="subpage" />

            <div className="max-w-6xl mx-auto space-y-4 relative z-10">
              <h1 className="font-heading font-bold text-3xl sm:text-5xl lg:text-5xl tracking-tight max-w-4xl text-white">
                Repairs and care
                <span className="block mt-1 sm:mt-2 text-white">
                  for your home.
                </span>
              </h1>

              <p className="mt-4 text-base sm:text-lg leading-relaxed max-w-2xl text-blue-100">
                Plumbing, leaks, wiring, cleaning and carpentry.
              </p>

              <div className="pt-2 flex flex-wrap items-center gap-4">
                <SakugaLink
                  href="/download"
                  className="inline-flex items-center gap-2 px-6 py-3 rounded-xl text-xs sm:text-sm font-semibold text-[#003399] bg-white hover:bg-blue-50 transition-all active:scale-[0.98]"
                >
                  <Smartphone className="h-4 w-4" />
                  <span>Book Home Specialist</span>
                  <ArrowRight className="h-4 w-4" />
                </SakugaLink>

                <SakugaLink
                  href="/services-catalog"
                  className={`inline-flex items-center gap-2 px-6 py-3 rounded-xl text-xs sm:text-sm font-semibold border transition-all active:scale-[0.98] border-white/40 text-white hover:bg-white/10`}
                >
                  <span>All Home Services</span>
                </SakugaLink>
              </div>
            </div>
          </section>

          {/* Core Safeguards for Family Homes */}
          <section className="px-4 sm:px-6 lg:px-8">
            <div className="max-w-6xl mx-auto">
              <div className={`rounded-2xl border p-8 sm:p-12 space-y-8 ${t.railBorder} ${t.cardBg}`}>
                <div className="max-w-2xl space-y-3">
                  <span className="text-xs font-medium text-[var(--brand-primary)] font-semibold">
                    Good to know
                  </span>
                  <h2 className={`text-2xl sm:text-3xl font-extrabold ${t.textPrimary}`}>
                    Before someone comes to your home
                  </h2>
                  <p className={`text-sm sm:text-base leading-relaxed ${t.textSecondary}`}>
                    Review the assigned specialist’s profile and booking details before confirming. Available checks and arrival steps can vary by service and branch.
                  </p>
                </div>

                <div className="grid grid-cols-1 sm:grid-cols-3 gap-6 pt-2">
                  <div className={`rounded-2xl border p-5 space-y-2.5 ${t.railBorder} ${t.surfaceBg}`}>
                    <ShieldCheck className="h-6 w-6 text-teal-500" />
                    <h3 className={`font-bold text-sm ${t.textPrimary}`}>
                      Specialist details
                    </h3>
                    <p className={`text-xs leading-relaxed ${t.textSecondary}`}>
                      Review the information shown in the assigned specialist’s profile and contact support if you need more details.
                    </p>
                  </div>

                  <div className={`rounded-2xl border p-5 space-y-2.5 ${t.railBorder} ${t.surfaceBg}`}>
                    <KeyRound className="h-6 w-6 text-blue-500" />
                    <h3 className={`font-bold text-sm ${t.textPrimary}`}>
                      Completion code
                    </h3>
                    <p className={`text-xs leading-relaxed ${t.textSecondary}`}>
                      Share your code only after you have checked the finished work.
                    </p>
                  </div>

                  <div className={`rounded-2xl border p-5 space-y-2.5 ${t.railBorder} ${t.surfaceBg}`}>
                    <Sparkles className="h-6 w-6 text-amber-500" />
                    <h3 className={`font-bold text-sm ${t.textPrimary}`}>
                      Agree on the work area
                    </h3>
                    <p className={`text-xs leading-relaxed ${t.textSecondary}`}>
                      Discuss access, furniture protection, and cleanup with the specialist before work begins.
                    </p>
                  </div>
                </div>
              </div>
            </div>
          </section>

          {/* Featured Home Services */}
          <section className="px-4 sm:px-6 lg:px-8">
            <div className="max-w-6xl mx-auto space-y-8">
              <div className="flex flex-col sm:flex-row sm:items-end justify-between gap-4">
                <div className="space-y-2">
                  <span className="text-xs font-medium text-[var(--brand-primary)] font-semibold">
                    CORE HOME TRADES
                  </span>
                  <h2 className={`text-2xl sm:text-3xl font-extrabold ${t.textPrimary}`}>
                    Engineered Solutions for Common Home Issues
                  </h2>
                </div>

                <Link
                  href="/services-catalog"
                  className="inline-flex items-center gap-1.5 text-xs font-semibold text-[var(--brand-primary)] dark:text-[var(--brand-primary)] hover:underline"
                >
                  <span>Explore All Services</span>
                  <ArrowRight className="h-3.5 w-3.5" />
                </Link>
              </div>

              {homeServices.length === 0 ? (
                <div className={`text-center py-16 px-4 rounded-2xl border ${t.railBorder} ${t.cardBg}`}>
                  <p className={`text-base font-semibold ${t.textPrimary}`}>
                    No home services published yet
                  </p>
                  <p className={`text-sm mt-1 max-w-md mx-auto ${t.textSecondary}`}>
                    Standardized residential maintenance packages will appear here once officially published.
                  </p>
                </div>
              ) : (
                <div className="grid grid-cols-1 md:grid-cols-2 gap-6">
                  {homeServices.map((service) => (
                    <div
                      key={service.slug}
                      className={`rounded-2xl border p-6 sm:p-8 flex flex-col justify-between space-y-6 ${t.railBorder} ${t.cardBg} hover:border-[#15E7CA]/40 transition`}
                    >
                      <div className="space-y-4">
                        <div className="flex items-center justify-between">
                          <span className="text-xs font-mono-code font-bold text-[#15E7CA] px-2.5 py-0.5 rounded-full bg-[#15E7CA]/10">
                            {service.categoryNameEn}
                          </span>
                          <span className="text-sm font-bold font-mono-code text-[var(--brand-primary)] dark:text-[var(--brand-primary)]">
                            {service.priceRangeEn}
                          </span>
                        </div>

                        <h3 className={`text-xl font-bold ${t.textPrimary}`}>
                          {service.nameEn}
                        </h3>

                        <p className={`text-xs sm:text-sm leading-relaxed ${t.textSecondary}`}>
                          {service.summaryEn}
                        </p>

                      </div>

                      <div className="pt-4 border-t flex items-center justify-between" style={{ borderColor: 'var(--border-subtle)' }}>
                        <Link
                          href={`/services-catalog/${service.slug}`}
                          className="inline-flex items-center gap-1 text-xs font-semibold text-[var(--brand-primary)] dark:text-[var(--brand-primary)] hover:underline"
                        >
                          <span>Full Trade Protocol</span>
                          <ArrowRight className="h-3 w-3" />
                        </Link>

                        <Link
                          href="/download"
                          className="inline-flex items-center gap-1.5 px-4 py-2 rounded-full text-xs font-semibold text-[var(--on-brand-primary)] bg-[var(--brand-primary)] hover:brightness-110 transition shadow-sm"
                        >
                          <Smartphone className="h-3.5 w-3.5" />
                          <span>Book Specialist</span>
                        </Link>
                      </div>
                    </div>
                  ))}
                </div>
              )}
            </div>
          </section>
        </div>
      )}
    </PublicPageShell>
  );
}
