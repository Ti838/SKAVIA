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
      titleEn: 'Tell us what you need',
      descEn:
        'Describe the job in your own words, and add your location and preferred time.',
      icon: FileText,
      accent: '#3898EC',
      badgeEn: 'Request',
      pointsEn: [
        'No calling around to find someone',
        'See an estimated price when one is available',
        'Your request goes to the right service branch',
      ],
    },
    {
      num: '02',
      titleEn: 'Agree on a specialist and price',
      descEn:
        'Look at the specialist’s profile, talk in the booking chat and accept a price before work starts.',
      icon: UserCheck,
      accent: '#15E7CA',
      badgeEn: 'Match',
      pointsEn: [
        'See the specialist’s review status',
        'Agree the final price in chat',
        'Nothing is charged before you accept',
      ],
    },
    {
      num: '03',
      titleEn: 'The work gets done',
      descEn:
        'Your specialist comes at the agreed time. Follow the progress and message them in the app.',
      icon: KeyRound,
      accent: '#06B6D4',
      badgeEn: 'Work',
      pointsEn: [
        'Follow the booking status',
        'Contact support from the booking',
        'Keep your completion code private for now',
      ],
    },
    {
      num: '04',
      titleEn: 'Check the work, then confirm',
      descEn:
        'Check the finished work first. Then share your completion code, which releases the payment to the specialist.',
      icon: Wallet,
      accent: '#10B981',
      badgeEn: 'Finish',
      pointsEn: [
        'Specialists normally receive 85%, and SKAVIA 15%',
        'Report a problem if something is not right',
        'Find your payment record in the app',
      ],
    },
  ];

  return (
    <PublicPageShell>
      {(t) => (
        <div className="space-y-16 pb-16 sm:pb-24">
          {/* Header */}
          <section className="relative px-4 sm:px-6 lg:px-8 py-16 sm:py-20 overflow-hidden">
            <HeroAtmosphere dark={t.dark} variant="subpage" />

            <div className="max-w-6xl mx-auto space-y-4 relative z-10">
              <h1 className="font-heading font-bold text-3xl sm:text-5xl lg:text-5xl tracking-tight max-w-4xl text-white">
                How SKAVIA works,
                <span className="block mt-1 sm:mt-2 text-white">
                  from request to finished job.
                </span>
              </h1>

              <p className="mt-4 text-base sm:text-lg leading-relaxed max-w-2xl text-blue-100">
                Four steps, all tracked in the app.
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
                    className={`rounded-2xl border p-6 sm:p-10 transition-all ${t.railBorder} ${t.cardBg} hover:border-[#15E7CA]/40 shadow-sm`}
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
                          className="inline-block text-[10px] font-medium font-bold px-2.5 py-0.5 rounded-full"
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
                className={`rounded-2xl border p-8 sm:p-12 text-center space-y-6 ${t.railBorder} ${t.cardBg} shadow-sm relative overflow-hidden`}
              >
                <div className="space-y-3 max-w-xl mx-auto">
                  <h2 className={`text-2xl sm:text-3xl font-extrabold ${t.textPrimary}`}>
                    Ready to book?
                  </h2>
                  <p className={`text-xs sm:text-sm leading-relaxed ${t.textSecondary}`}>
                    Get the SKAVIA app and send your first request.
                  </p>
                </div>

                <div className="flex flex-wrap items-center justify-center gap-4">
                  <SakugaLink
                    href="/download"
                    className="inline-flex items-center gap-2 px-6 py-3 rounded-xl text-xs sm:text-sm font-semibold text-[var(--on-brand-primary)] bg-[var(--brand-primary)] hover:brightness-110 shadow-sm transition-all active:scale-[0.98]"
                  >
                    <Smartphone className="h-4 w-4" />
                    <span>Download SKAVIA App</span>
                    <ArrowRight className="h-4 w-4" />
                  </SakugaLink>

                  <SakugaLink
                    href="/services-catalog"
                    className={`inline-flex items-center gap-2 px-6 py-3 rounded-xl text-xs sm:text-sm font-semibold border transition-all active:scale-[0.98] ${
                      t.dark
                        ? 'border-slate-800 bg-slate-900 text-white hover:bg-slate-800'
                        : 'border-slate-300 bg-white text-slate-900 hover:bg-slate-50'
                    }`}
                  >
                    <span>See services</span>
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
