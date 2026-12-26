'use client';

import Link from 'next/link';
import {
  ArrowRight,
  Coins,
  Hammer,
  Smartphone,
  Wallet,
} from 'lucide-react';
import { HeroAtmosphere } from '../components/HeroAtmosphere';
import { PublicPageShell } from '../components/PublicPageShell';
import { SakugaLink } from '@/components/sakuga';
import { WORKER_ONBOARDING_STEPS } from '../data/public-site-data';

export function SpecialistsScreen() {
  return (
    <PublicPageShell>
      {(t) => (
        <div className="space-y-16 pb-16 sm:pb-24">
          {/* Hero */}
          <section className="relative px-4 sm:px-6 lg:px-8 py-16 sm:py-20 overflow-hidden">
            <HeroAtmosphere dark={t.dark} variant="subpage" />

            <div className="max-w-[76rem] mx-auto space-y-4 relative z-10">
              <h1 className="font-heading font-extrabold text-[2.5rem] leading-[1.04] sm:text-6xl lg:text-[4.2rem] tracking-[-0.03em] max-w-4xl text-white">
                Find work
                <span className="block mt-1 sm:mt-2 text-white">
                  that fits your skills.
                </span>
              </h1>

              <p className="mt-4 text-base sm:text-lg leading-relaxed max-w-2xl text-blue-50">
                Create a profile, choose the jobs you want and keep track of your earnings in the SKAVIA app.
              </p>

              <div className="pt-2 flex flex-wrap items-center gap-4">
                <SakugaLink
                  href="/download"
                  className="inline-flex items-center gap-2 min-h-14 px-7 rounded-2xl text-base font-bold text-[#04133F] bg-[#15E7CA] hover:bg-white transition-all active:scale-[0.98]"
                >
                  <Smartphone className="h-4 w-4" />
                  <span>Join as a specialist</span>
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

          {/* 3 High-Impact Earnings & Benefits Cards */}
          <section className="px-4 sm:px-6 lg:px-8">
            <div className="max-w-[76rem] mx-auto grid grid-cols-1 sm:grid-cols-3 gap-6">
              <div className={`rounded-3xl border p-8 space-y-3 ${t.railBorder} ${t.cardBg} shadow-sm`}>
                <div className="flex items-center justify-between">
                  <span className="text-xs font-medium text-[var(--brand-primary)] font-bold">
                    You keep
                  </span>
                  <Wallet className="h-12 w-12 rounded-full bg-[linear-gradient(140deg,#0134AB,#0292D4)] p-3 text-white" aria-hidden="true" />
                </div>
                <div className={`text-3xl sm:text-4xl font-extrabold ${t.textPrimary}`}>
                  85% <span className="text-sm font-normal text-[var(--text-muted)]">of each job, as standard</span>
                </div>
                <p className={`text-base leading-relaxed ${t.textSecondary}`}>
                  SKAVIA’s standard fee is 15%. The rate for each booking is saved before you start.
                </p>
              </div>

              <div className={`rounded-3xl border p-8 space-y-3 ${t.railBorder} ${t.cardBg} shadow-sm`}>
                <div className="flex items-center justify-between">
                  <span className="text-xs font-medium text-[var(--brand-primary)] font-bold">
                    Payouts
                  </span>
                  <Coins className="h-12 w-12 rounded-full bg-[linear-gradient(140deg,#0134AB,#0292D4)] p-3 text-white" aria-hidden="true" />
                </div>
                <div className={`text-3xl sm:text-4xl font-extrabold ${t.textPrimary}`}>
                  Reviewed
                </div>
                <p className={`text-base leading-relaxed ${t.textSecondary}`}>
                  Our finance team checks every payout request. You can follow its status in the app.
                </p>
              </div>

              <div className={`rounded-3xl border p-8 space-y-3 ${t.railBorder} ${t.cardBg} shadow-sm`}>
                <div className="flex items-center justify-between">
                  <span className="text-xs font-medium text-[var(--brand-primary)] font-bold">
                    Your choice
                  </span>
                  <Hammer className="h-12 w-12 rounded-full bg-[linear-gradient(140deg,#0134AB,#0292D4)] p-3 text-white" aria-hidden="true" />
                </div>
                <div className={`text-3xl sm:text-4xl font-extrabold ${t.textPrimary}`}>
                  Pick your jobs
                </div>
                <p className={`text-base leading-relaxed ${t.textSecondary}`}>
                  Review the requested scope, required materials, and safety precautions with the customer before accepting work.
                </p>
              </div>
            </div>
          </section>

          {/* 4-Step Onboarding Process */}
          <section className="px-4 sm:px-6 lg:px-8">
            <div className="max-w-5xl mx-auto space-y-8">
              <div className="text-center max-w-2xl mx-auto space-y-3">
                <h2 className={`font-heading text-3xl sm:text-[2.6rem] leading-[1.1] tracking-tight font-extrabold ${t.textPrimary}`}>
                  How to join
                </h2>
              </div>

              <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-6">
                {WORKER_ONBOARDING_STEPS.map((step, idx) => (
                  <div key={idx} className={`rounded-3xl border p-6 space-y-3 ${t.railBorder} ${t.cardBg}`}>
                    <span className="text-xl font-bold font-heading text-[var(--brand-primary)] dark:text-[var(--brand-primary)]">
                      {step.step}
                    </span>
                    <p className={`text-base leading-relaxed ${t.textSecondary}`}>{step.detail}</p>
                  </div>
                ))}
              </div>
            </div>
          </section>

          {/* Code of Dignity & Respect */}
          <section className="px-4 sm:px-6 lg:px-8">
            <div className="max-w-5xl mx-auto">
              <div
                className={`rounded-3xl border p-8 sm:p-12 space-y-6 ${t.railBorder} ${t.cardBg} text-center`}
              >
                <div className="space-y-3 max-w-2xl mx-auto">
                  <h2 className={`font-heading text-3xl sm:text-[2.6rem] leading-[1.1] tracking-tight font-extrabold ${t.textPrimary}`}>
                    Ready to start?
                  </h2>
                  <p className={`text-base leading-relaxed ${t.textSecondary}`}>
                    Your profile is reviewed before you can take jobs. Always check the job details before you accept.
                  </p>
                </div>

                <div className="pt-2">
                  <Link
                    href="/download"
                    className="inline-flex items-center gap-2 px-6 py-3 rounded-full bg-[var(--brand-primary)] hover:brightness-110 text-[var(--on-brand-primary)] text-xs sm:text-sm font-semibold shadow-sm transition-all"
                  >
                    <Smartphone className="h-4 w-4" />
                    <span>Get the app and apply</span>
                    <ArrowRight className="h-4 w-4" />
                  </Link>
                </div>
              </div>
            </div>
          </section>
        </div>
      )}
    </PublicPageShell>
  );
}
