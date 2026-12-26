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
            <HeroAtmosphere art="HOME" dark={t.dark} variant="subpage" />

            <div className="max-w-[76rem] mx-auto space-y-4 relative z-10">
              <h1 className="font-heading font-extrabold text-[2.5rem] leading-[1.04] sm:text-6xl lg:text-[4.2rem] tracking-[-0.03em] max-w-4xl text-white">
                Repairs and care
                <span className="block mt-1 sm:mt-2 text-white">
                  for your home.
                </span>
              </h1>

              <p className="mt-4 text-base sm:text-lg leading-relaxed max-w-2xl text-blue-50">
                Plumbing, leaks, wiring, cleaning and carpentry.
              </p>

              <div className="pt-2 flex flex-wrap items-center gap-4">
                <SakugaLink
                  href="/download"
                  className="inline-flex items-center gap-2 min-h-14 px-7 rounded-2xl text-base font-bold text-[#04133F] bg-[#15E7CA] hover:bg-white transition-all active:scale-[0.98]"
                >
                  <Smartphone className="h-4 w-4" />
                  <span>Get the app to book</span>
                  <ArrowRight className="h-4 w-4" />
                </SakugaLink>

                <SakugaLink
                  href="/services-catalog"
                  className={`inline-flex items-center gap-2 min-h-14 px-7 rounded-2xl text-base font-bold transition-all active:scale-[0.98] bg-[#04133F]/55 text-white hover:bg-[#04133F]`}
                >
                  <span>See services</span>
                </SakugaLink>
              </div>
            </div>
          </section>

          {/* Core Safeguards for Family Homes */}
          <section className="px-4 sm:px-6 lg:px-8">
            <div className="max-w-[76rem] mx-auto">
              <div className={`space-y-10`}>
                <div className="max-w-2xl space-y-3">
                  <h2 className={`font-heading text-3xl sm:text-[2.6rem] leading-[1.1] tracking-tight font-extrabold ${t.textPrimary}`}>
                    Before someone comes to your home
                  </h2>
                  <p className={`text-lg leading-relaxed ${t.textSecondary}`}>
                    Look at the specialist’s profile and agree the price before you confirm.
                  </p>
                </div>

                <div className="grid grid-cols-1 sm:grid-cols-3 gap-6 pt-2">
                  <div className={`rounded-3xl p-7 space-y-3 ${t.cardBg}`}>
                    <ShieldCheck className="h-12 w-12 rounded-full bg-[linear-gradient(140deg,#0134AB,#0292D4)] p-3 text-white" aria-hidden="true" />
                    <h3 className={`font-heading font-extrabold text-xl tracking-tight ${t.textPrimary}`}>
                      Specialist details
                    </h3>
                    <p className={`text-base leading-relaxed ${t.textSecondary}`}>
                      Review the information shown in the assigned specialist’s profile and contact support if you need more details.
                    </p>
                  </div>

                  <div className={`rounded-3xl p-7 space-y-3 ${t.cardBg}`}>
                    <KeyRound className="h-12 w-12 rounded-full bg-[linear-gradient(140deg,#0134AB,#0292D4)] p-3 text-white" aria-hidden="true" />
                    <h3 className={`font-heading font-extrabold text-xl tracking-tight ${t.textPrimary}`}>
                      Completion code
                    </h3>
                    <p className={`text-base leading-relaxed ${t.textSecondary}`}>
                      Share your code only after you have checked the finished work.
                    </p>
                  </div>

                  <div className={`rounded-3xl p-7 space-y-3 ${t.cardBg}`}>
                    <Sparkles className="h-12 w-12 rounded-full bg-[linear-gradient(140deg,#0134AB,#0292D4)] p-3 text-white" aria-hidden="true" />
                    <h3 className={`font-heading font-extrabold text-xl tracking-tight ${t.textPrimary}`}>
                      Agree on the work area
                    </h3>
                    <p className={`text-base leading-relaxed ${t.textSecondary}`}>
                      Discuss access, furniture protection, and cleanup with the specialist before work begins.
                    </p>
                  </div>
                </div>
              </div>
            </div>
          </section>

          {/* Featured Home Services */}
          <section className="px-4 sm:px-6 lg:px-8">
            <div className="max-w-[76rem] mx-auto space-y-8">
              <div className="flex flex-col sm:flex-row sm:items-end justify-between gap-4">
                <div className="space-y-2">
                  <h2 className={`font-heading text-3xl sm:text-[2.6rem] leading-[1.1] tracking-tight font-extrabold ${t.textPrimary}`}>
                    Home services
                  </h2>
                </div>

                <Link
                  href="/services-catalog"
                  className="inline-flex items-center gap-1.5 text-base font-bold text-[var(--brand-primary)] dark:text-[var(--brand-primary)] hover:underline"
                >
                  <span>See all services</span>
                  <ArrowRight className="h-3.5 w-3.5" />
                </Link>
              </div>

              {homeServices.length === 0 ? (
                <div className={`text-center py-16 px-4 rounded-2xl border ${t.railBorder} ${t.cardBg}`}>
                  <p className={`text-base font-semibold ${t.textPrimary}`}>
                    No home services published yet
                  </p>
                  <p className={`text-sm mt-1 max-w-md mx-auto ${t.textSecondary}`}>
                    You can still post your job in the app and get a quote.
                  </p>
                </div>
              ) : (
                <div className="grid grid-cols-1 md:grid-cols-2 gap-6">
                  {homeServices.map((service) => (
                    <div
                      key={service.slug}
                      className={`rounded-3xl border p-6 sm:p-8 flex flex-col justify-between space-y-6 ${t.railBorder} ${t.cardBg} hover:border-[#15E7CA]/40 transition`}
                    >
                      <div className="space-y-4">
                        <div className="flex items-center justify-between">
                          <span className="text-xs font-heading font-bold text-[var(--brand-primary)] px-2.5 py-0.5 rounded-full bg-[var(--bg-surface-subtle)]">
                            {service.categoryNameEn}
                          </span>
                          <span className="text-sm font-bold font-heading text-[var(--brand-primary)] dark:text-[var(--brand-primary)]">
                            {service.priceRangeEn}
                          </span>
                        </div>

                        <h3 className={`text-xl font-bold ${t.textPrimary}`}>
                          {service.nameEn}
                        </h3>

                        <p className={`text-base leading-relaxed ${t.textSecondary}`}>
                          {service.summaryEn}
                        </p>

                      </div>

                      <div className="pt-4 border-t flex items-center justify-between" style={{ borderColor: 'var(--border-subtle)' }}>
                        <Link
                          href={`/services-catalog/${service.slug}`}
                          className="inline-flex items-center gap-1 text-base font-bold text-[var(--brand-primary)] dark:text-[var(--brand-primary)] hover:underline"
                        >
                          <span>See details</span>
                          <ArrowRight className="h-3 w-3" />
                        </Link>

                        <Link
                          href="/download"
                          className="inline-flex items-center gap-1.5 px-4 py-2 rounded-full text-xs font-semibold text-[var(--on-brand-primary)] bg-[var(--brand-primary)] hover:brightness-110 transition shadow-sm"
                        >
                          <Smartphone className="h-3.5 w-3.5" />
                          <span>Book in the app</span>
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
