'use client';

import Link from 'next/link';
import { ArrowLeft, ArrowRight, Smartphone, Zap } from 'lucide-react';
import { HeroAtmosphere } from '../components/HeroAtmosphere';
import { PublicPageShell } from '../components/PublicPageShell';
import type { PublicServiceDetail } from '../data/services-catalog-data';

export function ServiceDetailScreen({ service }: { service: PublicServiceDetail }) {
  return (
    <PublicPageShell>
      {(t) => (
        <div className="space-y-12 pb-16 sm:pb-24">
          <section className="px-4 pt-6 sm:px-6 lg:px-8">
            <div className="mx-auto flex max-w-5xl items-center gap-2 text-xs text-slate-500">
              <Link href="/" className="hover:text-[var(--brand-primary)]">Home</Link>
              <span>/</span>
              <Link href="/services-catalog" className="hover:text-[var(--brand-primary)]">Services</Link>
              <span>/</span>
              <span className={`truncate font-semibold ${t.textPrimary}`}>{service.nameEn}</span>
            </div>
          </section>

          <section className="relative overflow-hidden px-4 sm:px-6 lg:px-8">
            <HeroAtmosphere dark={t.dark} variant="technical" />
            <div className="relative z-10 mx-auto max-w-5xl space-y-5">
              <div className="flex flex-wrap items-center gap-3 text-xs">
                <span className="inline-flex items-center gap-1.5 rounded-full bg-blue-500/10 px-3 py-1 font-mono-code font-bold text-blue-600 dark:text-blue-300">
                  <Zap className="h-3.5 w-3.5" />{service.branchNameEn}
                </span>
                <span className="rounded-full border border-slate-300 px-3 py-1 font-mono-code text-slate-500 dark:border-slate-800">{service.categoryNameEn}</span>
              </div>
              <h1 className={`text-3xl font-extrabold tracking-tight sm:text-5xl ${t.textPrimary}`}>{service.nameEn}</h1>
              <p className={`max-w-3xl text-base leading-relaxed sm:text-lg ${t.textSecondary}`}>{service.summaryEn}</p>
            </div>
          </section>

          <section className="px-4 sm:px-6 lg:px-8">
            <div className="mx-auto grid max-w-5xl gap-8 lg:grid-cols-3">
              <article className={`space-y-4 rounded-3xl border p-6 sm:p-8 lg:col-span-2 ${t.railBorder} ${t.cardBg}`}>
                <h2 className={`text-xl font-bold ${t.textPrimary}`}>Published service information</h2>
                <p className={`whitespace-pre-line text-sm leading-7 ${t.textSecondary}`}>{service.summaryEn}</p>
                <p className="border-t pt-4 text-sm leading-6 text-slate-500" style={{ borderColor: 'var(--border-subtle)' }}>
                  Confirm the work scope, availability, and final quote in your service request before accepting the work.
                </p>
              </article>

              <aside className={`h-fit space-y-5 rounded-3xl border p-6 shadow-xl ${t.railBorder} ${t.cardBg}`}>
                <div>
                  <span className="text-[11px] font-mono-code uppercase tracking-wider text-slate-400">
                    {service.isPricePublic ? 'Published base price' : 'Price'}
                  </span>
                  <div className="mt-1 text-2xl font-extrabold font-mono-code text-[var(--brand-primary)] dark:text-[#15E7CA]">{service.priceRangeEn}</div>
                  <p className="mt-2 text-xs leading-5 text-slate-500">
                    {service.isPricePublic
                      ? 'This listed base price is subject to the confirmed work scope.'
                      : 'A quote is required. No price is published for this service.'}
                  </p>
                </div>
                <Link href="/download" className="inline-flex w-full items-center justify-center gap-2 rounded-2xl bg-[var(--brand-primary)] px-5 py-3 text-sm font-semibold text-[var(--on-brand-primary)] shadow-lg transition hover:brightness-110">
                  <Smartphone className="h-4 w-4" />Request this service in the app<ArrowRight className="h-4 w-4" />
                </Link>
                <Link href="/services-catalog" className="inline-flex w-full items-center justify-center gap-2 text-xs text-slate-500 transition hover:text-[var(--brand-primary)]">
                  <ArrowLeft className="h-3.5 w-3.5" />Back to Services
                </Link>
              </aside>
            </div>
          </section>
        </div>
      )}
    </PublicPageShell>
  );
}
