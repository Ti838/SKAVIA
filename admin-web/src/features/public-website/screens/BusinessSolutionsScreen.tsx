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
            <HeroAtmosphere dark={t.dark} variant="enterprise" />

            <div className="max-w-6xl mx-auto space-y-4 relative z-10">
              <h1 className="font-heading font-bold text-3xl sm:text-5xl lg:text-5xl tracking-tight max-w-4xl text-white">
                Maintenance and projects
                <span className="block mt-1 sm:mt-2 text-white">
                  for your business.
                </span>
              </h1>

              <p className="mt-4 text-base sm:text-lg leading-relaxed max-w-2xl text-blue-100">
                Tell us about your site. We plan the team, the stages and the price with you before work starts.
              </p>

              <div className="flex flex-wrap items-center gap-4 pt-1 max-w-3xl">
                {BUSINESS_HIGHLIGHTS.map((hl, idx) => (
                  <span
                    key={idx}
                    className={`inline-flex items-center gap-2 text-base text-white`}
                  >
                    <CheckCircle2 className="h-5 w-5 text-[#15E7CA] shrink-0" />
                    <span>{hl}</span>
                  </span>
                ))}
              </div>

              <div className="pt-2 flex flex-wrap items-center gap-4">
                <SakugaLink
                  href="/contact"
                  className="inline-flex items-center gap-2 px-6 py-3 rounded-xl text-xs sm:text-sm font-semibold text-[#003399] bg-white hover:bg-blue-50 transition-all active:scale-[0.98]"
                >
                  <Briefcase className="h-4 w-4" />
                  <span>Talk to us</span>
                  <ArrowRight className="h-4 w-4" />
                </SakugaLink>

                <SakugaLink
                  href="/services-catalog"
                  className={`inline-flex items-center gap-2 px-6 py-3 rounded-xl text-xs sm:text-sm font-semibold border transition-all active:scale-[0.98] border-white/40 text-white hover:bg-white/10`}
                >
                  <span>See services</span>
                </SakugaLink>
              </div>
            </div>
          </section>

          {/* 4 Corporate Core Solutions */}
          <section className="px-4 sm:px-6 lg:px-8">
            <div className="max-w-6xl mx-auto grid grid-cols-1 md:grid-cols-2 gap-6">
              {corporateOfferings.map((offering) => {
                const Icon = offering.icon;
                return (
                  <div
                    key={offering.titleEn}
                    className={`rounded-2xl border p-8 space-y-4 transition-all hover:border-[#15E7CA]/40 ${t.railBorder} ${t.cardBg} shadow-sm`}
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

                    <p className={`text-xs sm:text-sm leading-relaxed ${t.textSecondary}`}>
                      {offering.descEn}
                    </p>
                  </div>
                );
              })}
            </div>
          </section>

          {/* Single Point of Contact & Milestone Escrow */}
          <section className="px-4 sm:px-6 lg:px-8">
            <div className="max-w-6xl mx-auto">
              <div className={`rounded-2xl border p-8 sm:p-12 space-y-8 ${t.railBorder} ${t.cardBg}`}>
                <div className="max-w-2xl space-y-3">
                  <span className="text-xs font-medium text-[var(--brand-primary)] font-semibold">
                    One contact
                  </span>
                  <h2 className={`text-2xl sm:text-3xl font-extrabold ${t.textPrimary}`}>
                    One team for every trade
                  </h2>
                  <p className={`text-sm sm:text-base leading-relaxed ${t.textSecondary}`}>
                    Eliminate the headache of managing fragmented vendors across electrical, HVAC, and civil trades. SKAVIA bundles your entire commercial facility lifecycle under one audited corporate contract.
                  </p>
                </div>

                <div className="grid grid-cols-1 sm:grid-cols-3 gap-6 pt-2">
                  <div className={`rounded-2xl border p-5 space-y-2.5 ${t.railBorder} ${t.surfaceBg}`}>
                    <FileText className="h-6 w-6 text-blue-500" />
                    <h3 className={`font-bold text-sm ${t.textPrimary}`}>
                      Milestone Escrow Contracts
                    </h3>
                    <p className={`text-xs leading-relaxed ${t.textSecondary}`}>
                      Capital is released progressively as milestones are inspected and signed off.
                    </p>
                  </div>

                  <div className={`rounded-2xl border p-5 space-y-2.5 ${t.railBorder} ${t.surfaceBg}`}>
                    <BadgeCheck className="h-6 w-6 text-teal-400" />
                    <h3 className={`font-bold text-sm ${t.textPrimary}`}>
                      Official VAT Tax Invoices
                    </h3>
                    <p className={`text-xs leading-relaxed ${t.textSecondary}`}>
                      Digital platform receipts and milestone settlement audit trails.
                    </p>
                  </div>

                  <div className={`rounded-2xl border p-5 space-y-2.5 ${t.railBorder} ${t.surfaceBg}`}>
                    <Clock className="h-6 w-6 text-amber-500" />
                    <h3 className={`font-bold text-sm ${t.textPrimary}`}>
                      Contract response terms
                    </h3>
                    <p className={`text-xs leading-relaxed ${t.textSecondary}`}>
                      Any response-time commitment must be agreed in a signed contract before service begins.
                    </p>
                  </div>
                </div>
              </div>
            </div>
          </section>

          {/* CTA Banner */}
          <section className="px-4 sm:px-6 lg:px-8">
            <div className="max-w-4xl mx-auto text-center space-y-6">
              <h2 className={`text-2xl sm:text-3xl font-extrabold ${t.textPrimary}`}>
                Ready to Commission a SKAVIA Commercial Project?
              </h2>
              <div className="flex flex-wrap items-center justify-center gap-4">
                <Link
                  href="/contact"
                  className="inline-flex items-center gap-2 px-6 py-3 rounded-full bg-[var(--brand-primary)] hover:brightness-110 text-[var(--on-brand-primary)] text-xs sm:text-sm font-semibold shadow-sm transition-all"
                >
                  <Briefcase className="h-4 w-4" />
                  <span>Contact Operations Desk</span>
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
                  <span>View Mobile App</span>
                </Link>
              </div>
            </div>
          </section>
        </div>
      )}
    </PublicPageShell>
  );
}
