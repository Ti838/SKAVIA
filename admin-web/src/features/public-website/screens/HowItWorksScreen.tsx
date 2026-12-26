'use client';

import { ArrowRight, CheckCircle2, Smartphone } from 'lucide-react';
import {
  DoneScreen,
  Phone_ as Phone,
  QuoteScreen,
  RequestScreen,
  RIBBON,
  TrackScreen,
} from '../components/brand/AppPreview';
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
      Screen: RequestScreen,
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
      Screen: QuoteScreen,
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
      Screen: TrackScreen,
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
      Screen: DoneScreen,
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

            <div className="max-w-[76rem] mx-auto space-y-4 relative z-10">
              <h1 className="font-heading font-extrabold text-[2.5rem] leading-[1.04] sm:text-6xl lg:text-[4.2rem] tracking-[-0.03em] max-w-4xl text-white">
                How SKAVIA works,
                <span className="block mt-1 sm:mt-2 text-white">
                  from request to finished job.
                </span>
              </h1>

              <p className="mt-4 text-base sm:text-lg leading-relaxed max-w-2xl text-blue-50">
                Four steps, all tracked in the app.
              </p>
            </div>
          </section>

          {/* 4 Deep Lifecycle Stage Cards */}
          <section className="px-4 sm:px-6 lg:px-8">
            <ol className="mx-auto max-w-[76rem] space-y-16 sm:space-y-24">
              {detailedSteps.map((step, index) => (
                <li key={step.num} className="grid items-center gap-8 md:grid-cols-2 md:gap-16">
                  <div
                    aria-hidden="true"
                    className={`relative h-[25rem] overflow-hidden rounded-[2rem] sm:h-[29rem] ${index % 2 ? 'md:order-2' : ''}`}
                    style={{ background: RIBBON[index] }}
                  >
                    <div className="absolute left-1/2 top-10 -translate-x-1/2">
                      <Phone>
                        <step.Screen />
                      </Phone>
                    </div>
                  </div>
                  <div className="space-y-4">
                    <h2 className={`font-heading text-3xl font-extrabold leading-[1.1] tracking-tight sm:text-[2.6rem] ${t.textPrimary}`}>
                      {index + 1}. {step.titleEn}
                    </h2>
                    <p className={`max-w-xl text-lg leading-relaxed ${t.textSecondary}`}>{step.descEn}</p>
                    <ul className="space-y-3 pt-2 text-base">
                      {step.pointsEn.map((point) => (
                        <li key={point} className={`flex items-start gap-3 ${t.textPrimary}`}>
                          <CheckCircle2 className="mt-0.5 h-5 w-5 shrink-0 text-[var(--brand-primary)]" />
                          <span>{point}</span>
                        </li>
                      ))}
                    </ul>
                  </div>
                </li>
              ))}
            </ol>
          </section>

          {/* CTA Banner */}
          <section className="px-4 sm:px-6 lg:px-8">
            <div className="max-w-4xl mx-auto">
              <div
                className={`rounded-3xl border p-8 sm:p-12 text-center space-y-6 ${t.railBorder} ${t.cardBg} shadow-sm relative overflow-hidden`}
              >
                <div className="space-y-3 max-w-xl mx-auto">
                  <h2 className={`font-heading text-3xl sm:text-[2.6rem] leading-[1.1] tracking-tight font-extrabold ${t.textPrimary}`}>
                    Ready to book?
                  </h2>
                  <p className={`text-base leading-relaxed ${t.textSecondary}`}>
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
