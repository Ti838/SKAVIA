'use client';

import Link from 'next/link';
import {
  ArrowRight,
  BadgeCheck,
  Briefcase,
  CheckCircle2,
  Clock,
  Cpu,
  FileText,
  HardHat,
  Smartphone,
  Users,
} from 'lucide-react';
import { HeroAtmosphere } from '../components/HeroAtmosphere';
import { PublicPageShell } from '../components/PublicPageShell';
import { SakugaLink } from '@/components/sakuga';
import { BUSINESS_HIGHLIGHTS } from '../data/public-site-data';

export function BusinessSolutionsScreen() {
  const corporateOfferings = [
    {
      titleEn: 'Fit-outs and renovation',
      descEn:
        'Partitions, glass fronts, flooring and finishing for shops and offices.',
      icon: HardHat,
      accent: '#F97316',
    },
    {
      titleEn: 'Regular maintenance',
      descEn:
        'Planned visits for AC, electrical, plumbing and generators.',
      icon: Briefcase,
      accent: '#3898EC',
    },
    {
      titleEn: 'Networks and POS',
      descEn:
        'Cabling, cameras, Wi-Fi and POS terminals for one shop or many.',
      icon: Cpu,
      accent: '#8B5CF6',
    },
    {
      titleEn: 'A team leader on site',
      descEn:
        'One person who runs the work and keeps you up to date.',
      icon: Users,
      accent: '#15E7CA',
    },
  ];

  return (
    <PublicPageShell>
      {(t) => (
        <div className="space-y-16 pb-16 sm:pb-24">
          {/* Hero */}
          <section className="relative px-4 sm:px-6 lg:px-8 py-16 sm:py-20 overflow-hidden">
            <HeroAtmosphere art="BIZ" dark={t.dark} variant="enterprise" />

            <div className="max-w-[76rem] mx-auto space-y-4 relative z-10">
              <h1 className="font-heading font-extrabold text-[2.5rem] leading-[1.04] sm:text-6xl lg:text-[4.2rem] tracking-[-0.03em] max-w-4xl text-white">
                Maintenance and projects
                <span className="block mt-1 sm:mt-2 text-white">
                  for your business.
                </span>
              </h1>

              <p className="mt-4 text-base sm:text-lg leading-relaxed max-w-2xl text-blue-50">
                Tell us about your site. We plan the team, the stages and the price with you before work starts.
              </p>

              <div className="flex flex-wrap items-center gap-4 pt-1 max-w-3xl">
                {BUSINESS_HIGHLIGHTS.map((hl, idx) => (
                  <span
                    key={idx}
                    className={`inline-flex items-center gap-2 text-base text-white`}
                  >
                    <CheckCircle2 className="h-5 w-5 text-[var(--brand-primary)] shrink-0" />
                    <span>{hl}</span>
                  </span>
                ))}
              </div>

              <div className="pt-2 flex flex-wrap items-center gap-4">
                <SakugaLink
                  href="/contact"
                  className="inline-flex items-center gap-2 min-h-14 px-7 rounded-2xl text-base font-bold text-[#04133F] bg-[#15E7CA] hover:bg-white transition-all active:scale-[0.98]"
                >
                  <Briefcase className="h-4 w-4" />
                  <span>Talk to us</span>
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

          {/* 4 Corporate Core Solutions */}
          <section className="px-4 sm:px-6 lg:px-8">
            <div className="max-w-[76rem] mx-auto grid grid-cols-1 md:grid-cols-2 gap-6">
              {corporateOfferings.map((offering) => {
                const Icon = offering.icon;
                return (
                  <div
                    key={offering.titleEn}
                    className={`rounded-3xl border p-8 space-y-4 transition-all hover:border-[#15E7CA]/40 ${t.railBorder} ${t.cardBg} shadow-sm`}
                  >
                    <div
                      className="h-12 w-12 rounded-2xl flex items-center justify-center"
                      style={{ backgroundColor: `${offering.accent}15`, color: offering.accent }}
                    >
                      <Icon className="h-6 w-6" />
                    </div>

                    <h3 className={`text-xl font-bold ${t.textPrimary}`}>
                      {offering.titleEn}
                    </h3>

                    <p className={`text-base leading-relaxed ${t.textSecondary}`}>
                      {offering.descEn}
                    </p>
                  </div>
                );
              })}
            </div>
          </section>

          {/* Single Point of Contact & Milestone Escrow */}
          <section className="px-4 sm:px-6 lg:px-8">
            <div className="max-w-[76rem] mx-auto">
              <div className={`space-y-10`}>
                <div className="max-w-2xl space-y-3">
                  <h2 className={`font-heading text-3xl sm:text-[2.6rem] leading-[1.1] tracking-tight font-extrabold ${t.textPrimary}`}>
                    One team for every trade
                  </h2>
                  <p className={`text-lg leading-relaxed ${t.textSecondary}`}>
                    Instead of calling a separate electrician, AC technician and builder, you deal with one SKAVIA team leader who plans the work with you.
                  </p>
                </div>

                <div className="grid grid-cols-1 sm:grid-cols-3 gap-6 pt-2">
                  <div className={`rounded-3xl p-7 space-y-3 ${t.cardBg}`}>
                    <FileText className="h-12 w-12 rounded-full bg-[linear-gradient(140deg,#0134AB,#0292D4)] p-3 text-white" aria-hidden="true" />
                    <h3 className={`font-heading font-extrabold text-xl tracking-tight ${t.textPrimary}`}>
                      Pay by milestone
                    </h3>
                    <p className={`text-base leading-relaxed ${t.textSecondary}`}>
                      The work is split into stages. Each payment is released after you check that stage.
                    </p>
                  </div>

                  <div className={`rounded-3xl p-7 space-y-3 ${t.cardBg}`}>
                    <BadgeCheck className="h-12 w-12 rounded-full bg-[linear-gradient(140deg,#0134AB,#0292D4)] p-3 text-white" aria-hidden="true" />
                    <h3 className={`font-heading font-extrabold text-xl tracking-tight ${t.textPrimary}`}>
                      Receipts for every payment
                    </h3>
                    <p className={`text-base leading-relaxed ${t.textSecondary}`}>
                      Each payment has a receipt in the app that you can download as a PDF.
                    </p>
                  </div>

                  <div className={`rounded-3xl p-7 space-y-3 ${t.cardBg}`}>
                    <Clock className="h-12 w-12 rounded-full bg-[linear-gradient(140deg,#0134AB,#0292D4)] p-3 text-white" aria-hidden="true" />
                    <h3 className={`font-heading font-extrabold text-xl tracking-tight ${t.textPrimary}`}>
                      Response times in writing
                    </h3>
                    <p className={`text-base leading-relaxed ${t.textSecondary}`}>
                      If you need a fixed response time, we agree it in a contract before the work starts.
                    </p>
                  </div>
                </div>
              </div>
            </div>
          </section>

          {/* CTA Banner */}
          <section className="px-4 sm:px-6 lg:px-8">
            <div className="max-w-4xl mx-auto text-center space-y-6">
              <h2 className={`font-heading text-3xl sm:text-[2.6rem] leading-[1.1] tracking-tight font-extrabold ${t.textPrimary}`}>
                Have a project in mind?
              </h2>
              <div className="flex flex-wrap items-center justify-center gap-4">
                <Link
                  href="/contact"
                  className="inline-flex items-center gap-2 px-6 py-3 rounded-full bg-[var(--brand-primary)] hover:brightness-110 text-[var(--on-brand-primary)] text-xs sm:text-sm font-semibold shadow-sm transition-all"
                >
                  <Briefcase className="h-4 w-4" />
                  <span>Talk to us</span>
                  <ArrowRight className="h-4 w-4" />
                </Link>

                <Link
                  href="/download"
                  className={`inline-flex items-center gap-2 px-6 py-3 rounded-xl text-xs sm:text-sm font-semibold border transition-all ${
                    t.dark
                      ? 'border-slate-800 bg-slate-900 text-white hover:bg-slate-800'
                      : 'border-slate-300 bg-white text-slate-900 hover:bg-slate-50'
                  }`}
                >
                  <Smartphone className="h-4 w-4" />
                  <span>Get the app</span>
                </Link>
              </div>
            </div>
          </section>
        </div>
      )}
    </PublicPageShell>
  );
}
