'use client';

import Link from 'next/link';
import {
  ArrowRight,
  CheckCircle2,
  ShieldCheck,
  Smartphone,
} from 'lucide-react';
import { HeroAtmosphere } from '../components/HeroAtmosphere';
import { PublicPageShell } from '../components/PublicPageShell';
import { SakugaLink } from '@/components/sakuga';
import type { BranchLandingMeta } from '../data/branch-landing-data';
import { PUBLIC_SERVICES, type PublicServiceDetail } from '../data/services-catalog-data';

export function BranchDetailScreen({
  branch,
  services = PUBLIC_SERVICES,
}: {
  branch: BranchLandingMeta;
  services?: PublicServiceDetail[];
}) {
  const branchServices = services.filter(
    (s) => s.branchCode.toUpperCase() === branch.code
  );

  return (
    <PublicPageShell>
      {(t) => (
        <div className="space-y-16 pb-16 sm:pb-24">
          <section className="relative px-4 sm:px-6 lg:px-8 pt-6 pb-12 sm:pt-8 sm:pb-16 overflow-hidden">
            <HeroAtmosphere dark={t.dark} variant="subpage" />

            <div className="max-w-4xl mx-auto text-center space-y-4 relative z-10">
              <span
                className="inline-flex items-center gap-2 rounded-full border px-3 py-1 text-xs font-mono-code font-semibold uppercase tracking-wider"
                style={{
                  borderColor: `${branch.accentHex}40`,
                  backgroundColor: `${branch.accentHex}14`,
                  color: branch.accentHex,
                }}
              >
                {branch.code} · {branch.name}
              </span>

              <h1 className="font-heading font-extrabold text-3xl sm:text-5xl lg:text-6xl tracking-tight text-neutral-900 dark:text-white">
                {branch.headlineTop}
                <span className="block mt-1 sm:mt-2 bg-gradient-to-r from-[#003399] via-[#3898EC] to-[#15E7CA] bg-clip-text text-transparent">
                  {branch.headlineAccent}
                </span>
              </h1>

              <p className="mt-4 text-base sm:text-lg leading-relaxed max-w-2xl mx-auto text-neutral-600 dark:text-neutral-400">
                {branch.summary}
              </p>

              <div className="pt-2 flex flex-wrap items-center justify-center gap-4">
                <SakugaLink
                  href="/download"
                  className="inline-flex items-center gap-2 px-6 py-3 rounded-full text-xs sm:text-sm font-semibold text-white shadow-lg shadow-blue-900/20 bg-gradient-to-r from-[#003399] to-[#06B6D4] hover:brightness-110 transition-all active:scale-[0.98]"
                >
                  <Smartphone className="h-4 w-4" />
                  <span>Book {branch.code} Specialist</span>
                  <ArrowRight className="h-4 w-4" />
                </SakugaLink>

                <SakugaLink
                  href={`/services-catalog?branch=${branch.code}`}
                  className={`inline-flex items-center gap-2 px-6 py-3 rounded-full text-xs sm:text-sm font-semibold border transition-all active:scale-[0.98] ${
                    t.dark
                      ? 'border-slate-800 bg-slate-900/80 text-white hover:bg-slate-800'
                      : 'border-slate-300 bg-white text-slate-900 hover:bg-slate-50'
                  }`}
                >
                  <span>Browse {branch.code} Services</span>
                </SakugaLink>
              </div>
            </div>
          </section>

          <section className="px-4 sm:px-6 lg:px-8">
            <div className="max-w-6xl mx-auto">
              <div className={`rounded-3xl border p-8 sm:p-12 space-y-8 ${t.railBorder} ${t.cardBg}`}>
                <div className="max-w-2xl space-y-3">
                  <span
                    className="text-xs font-mono-code uppercase tracking-wider font-semibold"
                    style={{ color: branch.accentHex }}
                  >
                    {branch.protocolTag}
                  </span>
                  <h2 className={`text-2xl sm:text-3xl font-extrabold ${t.textPrimary}`}>
                    {branch.protocolTitle}
                  </h2>
                  <p className={`text-sm sm:text-base leading-relaxed ${t.textSecondary}`}>
                    {branch.protocolDescription}
                  </p>
                </div>

                <div className="grid grid-cols-1 sm:grid-cols-3 gap-6 pt-2">
                  {branch.safeguards.map((item) => (
                    <div
                      key={item.title}
                      className={`rounded-2xl border p-5 space-y-2.5 ${t.railBorder} ${t.surfaceBg}`}
                    >
                      <ShieldCheck className="h-6 w-6" style={{ color: branch.accentHex }} />
                      <h3 className={`font-bold text-sm ${t.textPrimary}`}>
                        {item.title}
                      </h3>
                      <p className={`text-xs leading-relaxed ${t.textSecondary}`}>
                        {item.description}
                      </p>
                    </div>
                  ))}
                </div>
              </div>
            </div>
          </section>

          <section className="px-4 sm:px-6 lg:px-8">
            <div className="max-w-6xl mx-auto space-y-6">
              <div className="flex flex-wrap items-end justify-between gap-4">
                <div>
                  <span className="text-xs font-mono-code uppercase tracking-wider text-[#3898EC] font-semibold">
                    PUBLISHED CATALOG
                  </span>
                  <h2 className={`text-2xl sm:text-3xl font-extrabold mt-1 ${t.textPrimary}`}>
                    Active {branch.name} Services ({branchServices.length})
                  </h2>
                </div>
                <Link
                  href="/services-catalog"
                  className="text-sm font-semibold text-[#3898EC] hover:underline inline-flex items-center gap-1"
                >
                  <span>Full Services Catalog</span>
                  <ArrowRight className="h-4 w-4" />
                </Link>
              </div>

              {branchServices.length === 0 ? (
                <div className={`rounded-2xl border p-8 text-center space-y-3 ${t.railBorder} ${t.cardBg}`}>
                  <p className={`text-sm font-medium ${t.textPrimary}`}>
                    Custom {branch.name} requests are open in the SKAVIA mobile app.
                  </p>
                  <p className={`text-xs ${t.textSecondary}`}>
                    Post your exact scope in the app to receive structured quotes from verified {branch.code} specialists.
                  </p>
                </div>
              ) : (
                <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">
                  {branchServices.map((service) => (
                    <Link
                      key={service.slug}
                      href={`/services-catalog/${service.slug}`}
                      className={`group rounded-2xl border p-6 space-y-3 transition-all hover:border-[#3898EC]/50 ${t.railBorder} ${t.cardBg}`}
                    >
                      <div className="flex items-center justify-between gap-2">
                        <span className="rounded-full bg-[var(--bg-surface-subtle)] px-2.5 py-0.5 text-[11px] font-mono-code font-semibold text-[var(--text-secondary)]">
                          {service.categoryNameEn}
                        </span>
                        <CheckCircle2 className="h-4 w-4 text-teal-500 shrink-0" />
                      </div>
                      <h3 className={`font-bold text-base ${t.textPrimary} group-hover:text-[var(--brand-primary)] transition-colors`}>
                        {service.nameEn}
                      </h3>
                      <p className={`text-xs leading-relaxed line-clamp-3 ${t.textSecondary}`}>
                        {service.summaryEn}
                      </p>
                      <div className="pt-2 flex items-center justify-between text-xs font-semibold text-[#3898EC]">
                        <span>{service.priceRangeEn}</span>
                        <span className="inline-flex items-center gap-1">
                          Details <ArrowRight className="h-3.5 w-3.5" />
                        </span>
                      </div>
                    </Link>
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
