'use client';

import {
  ArrowRight,
  CheckCircle2,
  FileText,
  KeyRound,
  Smartphone,
  UserCheck,
  Wallet,
} from 'lucide-react';
import { HeroAtmosphere } from '../components/HeroAtmosphere';
import { PublicPageShell } from '../components/PublicPageShell';
import { SakugaLink } from '@/components/sakuga';

export function HowItWorksScreen() {
  const detailedSteps = [
    {
      num: '01',
      titleEn: 'Explain Your Requirement Once',
      descEn:
        'Submit what you need in natural English or trade terms. Our scoping engine breaks it down into required trade skills, estimates tools, and provides upfront transparent pricing.',
      icon: FileText,
      accent: '#3898EC',
      badgeEn: 'Dynamic Scoping',
      pointsEn: [
        'No endless phone calls haggling with unaccountable brokers',
        'Transparent BDT price estimates before you confirm',
        'Automatic selection of correct branch (HOME, TECH, AGRI, etc.)',
      ],
    },
    {
      num: '02',
      titleEn: 'Verified Specialist Matching & Dispatch',
      descEn:
        'SKAVIA assigns your task to a background-checked specialist from the specific trade branch. Track their real-time transit on the in-app map with verified photo, NID badge, and ratings.',
      icon: UserCheck,
      accent: '#15E7CA',
      badgeEn: '100% NID Verified',
      pointsEn: [
        'Government biometric NID verified & permanent address checked',
        'Level-3 technical skill testing by SKAVIA master engineers',
        'Live GPS arrival countdown right in your mobile app',
      ],
    },
    {
      num: '03',
      titleEn: 'Physical Arrival Handshake OTP',
      descEn:
        'A secure, confidential 4-digit OTP is generated exclusively on your phone. You share this code ONLY when the technician physically arrives at your door. The timer cannot start without this handshake.',
      icon: KeyRound,
      accent: '#06B6D4',
      badgeEn: 'Zero Phantom Bookings',
      pointsEn: [
        'Guarantees physical technician presence before work begins',
        'Completely eliminates fake arrivals and billing disputes',
        'Activates official SKAVIA comprehensive property damage protection',
      ],
    },
    {
      num: '04',
      titleEn: 'Server-Verified Payment & Digital Sign-off',
      descEn:
        'Online payments are verified server-side via SSLCommerz. The technician completes the work under standard SOPs, you confirm completion with OTP, and worker ledger balance updates upon verification.',
      icon: Wallet,
      accent: '#10B981',
      badgeEn: '85/15 Fair Settlement',
      pointsEn: [
        '85% of order value allocates to the technician balance with zero broker cuts',
        '15% platform fee funds operations, verification, and dispute support',
        'Digital receipt and completion record saved to your account',
      ],
    },
  ];

  return (
    <PublicPageShell>
      {(t) => (
        <div className="space-y-16 pb-16 sm:pb-24">
          {/* Header */}
          <section className="relative px-4 sm:px-6 lg:px-8 pt-6 pb-12 sm:pt-8 sm:pb-16 overflow-hidden">
            <HeroAtmosphere dark={t.dark} variant="subpage" />

            <div className="max-w-4xl mx-auto text-center space-y-4 relative z-10">
              <h1 className="font-heading font-extrabold text-3xl sm:text-5xl lg:text-6xl tracking-tight text-neutral-900 dark:text-white">
                How SKAVIA Delivers
                <span className="block mt-1 sm:mt-2 bg-gradient-to-r from-[#003399] via-[#3898EC] to-[#15E7CA] bg-clip-text text-transparent">
                  Guaranteed Quality.
                </span>
              </h1>

              <p className="mt-4 text-base sm:text-lg leading-relaxed max-w-2xl mx-auto text-neutral-600 dark:text-neutral-400">
                From natural requirement scoping to physical OTP arrival and verified settlement: a transparent four-stage process.
              </p>
            </div>
          </section>

          {/* 4 Deep Lifecycle Stage Cards */}
          <section className="px-4 sm:px-6 lg:px-8">
            <div className="max-w-5xl mx-auto space-y-8">
              {detailedSteps.map((step) => {
                const Icon = step.icon;
                return (
                  <div
                    key={step.num}
                    className={`rounded-3xl border p-6 sm:p-10 transition-all ${t.railBorder} ${t.cardBg} hover:border-[#15E7CA]/40 shadow-xl`}
                  >
                    <div className="grid grid-cols-1 md:grid-cols-12 gap-6 items-start">
                      {/* Left: Step number and Icon (3 cols) */}
                      <div className="md:col-span-3 space-y-3">
                        <span className="text-3xl sm:text-4xl font-extrabold font-mono-code text-[var(--brand-primary)] dark:text-[var(--brand-primary)]">
                          {step.num}
                        </span>
                        <div
                          className="h-12 w-12 rounded-2xl flex items-center justify-center"
                          style={{ backgroundColor: `${step.accent}15`, color: step.accent }}
                        >
                          <Icon className="h-6 w-6" />
                        </div>
                        <span
                          className="inline-block text-[10px] font-mono-code uppercase tracking-wider font-bold px-2.5 py-0.5 rounded-full"
                          style={{ backgroundColor: `${step.accent}15`, color: step.accent }}
                        >
                          {step.badgeEn}
                        </span>
                      </div>

                      {/* Right: Content & Bullet points (9 cols) */}
                      <div className="md:col-span-9 space-y-4">
                        <h2 className={`text-xl sm:text-2xl font-bold ${t.textPrimary}`}>
                          {step.titleEn}
                        </h2>

                        <p className={`text-sm sm:text-base leading-relaxed ${t.textSecondary}`}>
                          {step.descEn}
                        </p>

                        <ul className="space-y-2 pt-2 text-xs sm:text-sm">
                          {step.pointsEn.map((pt, pIdx) => (
                            <li key={pIdx} className={`flex items-start gap-2.5 ${t.textSecondary}`}>
                              <CheckCircle2 className="h-4 w-4 text-teal-500 shrink-0 mt-0.5" />
                              <span>{pt}</span>
                            </li>
                          ))}
                        </ul>
                      </div>
                    </div>
                  </div>
                );
              })}
            </div>
          </section>

          {/* CTA Banner */}
          <section className="px-4 sm:px-6 lg:px-8">
            <div className="max-w-4xl mx-auto">
              <div
                className={`rounded-3xl border p-8 sm:p-12 text-center space-y-6 ${t.railBorder} ${t.cardBg} shadow-2xl relative overflow-hidden`}
              >
                <div className="space-y-3 max-w-xl mx-auto">
                  <h2 className={`text-2xl sm:text-3xl font-extrabold ${t.textPrimary}`}>
                    Experience Accountable Service Today
                  </h2>
                  <p className={`text-xs sm:text-sm leading-relaxed ${t.textSecondary}`}>
                    Download the official SKAVIA Android application to submit your first service requirement.
                  </p>
                </div>

                <div className="flex flex-wrap items-center justify-center gap-4">
                  <SakugaLink
                    href="/download"
                    className="inline-flex items-center gap-2 px-6 py-3 rounded-full text-xs sm:text-sm font-semibold text-[var(--on-brand-primary)] bg-[var(--brand-primary)] hover:brightness-110 shadow-lg shadow-blue-900/25 transition-all active:scale-[0.98]"
                  >
                    <Smartphone className="h-4 w-4" />
                    <span>Download SKAVIA App</span>
                    <ArrowRight className="h-4 w-4" />
                  </SakugaLink>

                  <SakugaLink
                    href="/services-catalog"
                    className={`inline-flex items-center gap-2 px-6 py-3 rounded-full text-xs sm:text-sm font-semibold border transition-all active:scale-[0.98] ${
                      t.dark
                        ? 'border-slate-800 bg-slate-900 text-white hover:bg-slate-800'
                        : 'border-slate-300 bg-white text-slate-900 hover:bg-slate-50'
                    }`}
                  >
                    <span>Explore Rate Cards</span>
                  </SakugaLink>
                </div>
              </div>
            </div>
          </section>
        </div>
      )}
    </PublicPageShell>
  );
}
