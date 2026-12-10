'use client';

import { useState } from 'react';
import Link from 'next/link';
import { ArrowLeft, Globe2 } from 'lucide-react';
import { HeroAtmosphere } from './components/HeroAtmosphere';
import { PublicPageShell } from './components/PublicPageShell';

export interface LegalSection {
  heading: string;
  headingBn?: string;
  body: string;
  bodyBn?: string;
}

export function LegalDocumentScreen({
  title,
  titleBn,
  subtitle,
  subtitleBn,
  documentCode,
  lastUpdated = 'December 2026',
  sections,
}: {
  title: string;
  titleBn?: string;
  subtitle: string;
  subtitleBn?: string;
  documentCode?: string;
  lastUpdated?: string;
  sections: LegalSection[];
}) {
  const [lang, setLang] = useState<'bilingual' | 'en' | 'bn'>('bilingual');
  const resolvedDocId =
    documentCode || `SKV-LEGAL-${title.replace(/[^A-Za-z0-9]/g, '').slice(0, 8).toUpperCase()}`;

  const activeTitle = lang === 'bn' && titleBn ? titleBn : title;
  const activeSubtitle = lang === 'bn' && subtitleBn ? subtitleBn : subtitle;

  return (
    <PublicPageShell>
      {(t) => (
        <div className="space-y-12 pt-4 pb-16 sm:pt-6 sm:pb-24">
          {/* Header */}
          <section className="relative px-4 sm:px-6 lg:px-8 overflow-hidden">
            <HeroAtmosphere dark={t.dark} variant="subpage" />
            <div className="max-w-4xl mx-auto text-center space-y-4 relative z-10">
              <h1 className="font-heading font-extrabold text-3xl sm:text-5xl lg:text-6xl tracking-tight text-neutral-900 dark:text-white">
                {activeTitle}
              </h1>

              {lang === 'bilingual' && titleBn && (
                <p className="font-bengali text-lg sm:text-xl font-bold text-[var(--brand-primary)] dark:text-[var(--brand-primary)]">
                  {titleBn}
                </p>
              )}

              <p className="mt-4 text-base sm:text-lg max-w-2xl mx-auto leading-relaxed text-neutral-600 dark:text-neutral-400">
                {activeSubtitle} &middot; Effective {lastUpdated} &middot; Headquartered in Dhaka, Bangladesh
              </p>
            </div>
          </section>

          {/* Document Content */}
          <section className="px-4 sm:px-6 lg:px-8">
            <div className="max-w-3xl mx-auto space-y-8">
              <div className="flex flex-wrap items-center justify-between gap-3 pb-2 border-b border-[var(--border-subtle)] dark:border-[var(--border-subtle)]">
                <Link
                  href="/"
                  className="inline-flex items-center gap-1.5 text-xs font-semibold text-[var(--brand-primary)] dark:text-[var(--brand-primary)] hover:underline"
                >
                  <ArrowLeft className="h-3.5 w-3.5" />
                  <span>Return to Home</span>
                </Link>

                <div className="flex items-center gap-3">
                  <div className="inline-flex items-center rounded-full border border-[var(--border-subtle)] dark:border-neutral-700 p-0.5 text-[11px] font-semibold">
                    <Globe2 className="h-3.5 w-3.5 mx-1.5 text-neutral-400" />
                    {(['bilingual', 'en', 'bn'] as const).map((mode) => (
                      <button
                        key={mode}
                        type="button"
                        onClick={() => setLang(mode)}
                        className={`px-2.5 py-1 rounded-full transition ${
                          lang === mode
                            ? 'bg-[var(--brand-primary)] text-[var(--on-brand-primary)]'
                            : 'text-neutral-500 hover:text-neutral-900 dark:hover:text-white'
                        }`}
                      >
                        {mode === 'bilingual' ? 'EN + বাংলা' : mode === 'en' ? 'English' : 'বাংলা'}
                      </button>
                    ))}
                  </div>
                  <span className="text-xs font-mono text-neutral-400">
                    ID: {resolvedDocId}
                  </span>
                </div>
              </div>

              <div className={`rounded-3xl border p-6 sm:p-10 space-y-8 ${t.railBorder} ${t.cardBg} shadow-sm backdrop-blur-md`}>
                {sections.map((sec, idx) => (
                  <div key={idx} className="space-y-3">
                    <h2 className={`font-heading text-lg sm:text-xl font-bold tracking-tight ${t.textPrimary}`}>
                      {lang === 'bn' && sec.headingBn ? sec.headingBn : sec.heading}
                    </h2>
                    {lang === 'bilingual' && sec.headingBn && (
                      <p className="text-xs font-bengali font-semibold text-[var(--brand-primary)] dark:text-[var(--brand-primary)]">
                        {sec.headingBn}
                      </p>
                    )}
                    {lang !== 'bn' && (
                      <p className={`text-xs sm:text-sm leading-relaxed ${t.textSecondary}`}>
                        {sec.body}
                      </p>
                    )}
                    {lang !== 'en' && sec.bodyBn && (
                      <p className={`text-xs sm:text-sm leading-relaxed font-bengali ${lang === 'bn' ? t.textSecondary : 'text-neutral-500 dark:text-neutral-400 pt-1'}`}>
                        {sec.bodyBn}
                      </p>
                    )}
                  </div>
                ))}
              </div>
            </div>
          </section>
        </div>
      )}
    </PublicPageShell>
  );
}
