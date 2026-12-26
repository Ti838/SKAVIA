'use client';

import { useState } from 'react';
import Link from 'next/link';
import {
  ChevronDown,
  Search,
  Smartphone,
} from 'lucide-react';
import { HeroAtmosphere } from '../components/HeroAtmosphere';
import { PublicPageShell } from '../components/PublicPageShell';

interface CategorizedFaq {
  category: 'general' | 'otp' | 'payments' | 'workers' | 'corporate';
  categoryLabelEn: string;
  qEn: string;
  aEn: string;
}

const EXTENDED_FAQS: CategorizedFaq[] = [
  {
    category: 'general',
    categoryLabelEn: 'General & Safety',
    qEn: 'What is SKAVIA?',
    aEn: 'An app for booking skilled work. You send a request, agree the price with a specialist, and follow the job until it is finished.',
  },
  {
    category: 'otp',
    categoryLabelEn: 'Completion code',
    qEn: 'When should I share my completion code?',
    aEn: 'Only after you have checked the finished work. Sharing the code completes the job and releases the payment. Do not share it when the specialist arrives.',
  },
  {
    category: 'payments',
    categoryLabelEn: 'Payment & settlement',
    qEn: 'What does SKAVIA charge?',
    aEn: 'You pay the price you agreed, with nothing added. Our standard fee is 15% of that price, and the specialist receives the other 85%.',
  },
  {
    category: 'general',
    categoryLabelEn: 'General & Safety',
    qEn: 'What if something goes wrong?',
    aEn: 'Report it in the app or call us at 01779976858 before you share your completion code. Our team reviews each case, including any refund.',
  },
  {
    category: 'workers',
    categoryLabelEn: 'Specialists & Payouts',
    qEn: 'How much do specialists earn and when are they paid?',
    aEn: 'Specialists normally receive 85% of the agreed price. Our finance team checks each payout request before it is sent.',
  },
  {
    category: 'corporate',
    categoryLabelEn: 'For businesses',
    qEn: 'Can I book a team for my business?',
    aEn: 'Yes. Tell us about the project through the contact form, and we will agree the team, stages and payments with you before work starts.',
  },
];

export function FaqScreen() {
  const [search, setSearch] = useState('');
  const [selectedCategory, setSelectedCategory] = useState<string>('ALL');
  const [openIdx, setOpenIdx] = useState<number | null>(0);

  const filteredFaqs = EXTENDED_FAQS.filter((item) => {
    const matchesCat = selectedCategory === 'ALL' || item.category === selectedCategory;
    const q = search.trim().toLowerCase();
    if (!q) return matchesCat;

    const matchesQuery =
      item.qEn.toLowerCase().includes(q) ||
      item.aEn.toLowerCase().includes(q);

    return matchesCat && matchesQuery;
  });

  return (
    <PublicPageShell>
      {(t) => (
        <div className="space-y-12 pb-16 sm:pb-24">
          {/* Header */}
          <section className="relative px-4 sm:px-6 lg:px-8 py-16 sm:py-20 overflow-hidden">
            <HeroAtmosphere dark={t.dark} variant="subpage" />
            <div className="max-w-[76rem] mx-auto space-y-4 relative z-10">
              <h1 className="font-heading font-extrabold text-[2.5rem] leading-[1.04] sm:text-6xl lg:text-[4.2rem] tracking-[-0.03em] max-w-4xl text-white">
                Frequently Asked
                <span className="block mt-1 sm:mt-2 text-white">
                  questions and answers.
                </span>
              </h1>

              <p className="mt-4 text-base sm:text-lg max-w-2xl leading-relaxed text-blue-50">
                Answers about booking confirmations, payments, specialist requests, and support.
              </p>
            </div>
          </section>

          {/* Search & Filter Tabs */}
          <section className="px-4 sm:px-6 lg:px-8">
            <div className="max-w-4xl mx-auto space-y-4">
              {/* Search input */}
              <div className="relative">
                <Search className="absolute left-4 top-1/2 -translate-y-1/2 h-4 w-4 text-slate-400" />
                <input
                  type="text"
                  value={search}
                  onChange={(e) => setSearch(e.target.value)}
                  placeholder="Search questions"
                  className={`w-full pl-11 pr-4 py-3 rounded-2xl border text-xs sm:text-sm outline-none transition ${
                    t.dark
                      ? 'bg-slate-900 border-slate-800 text-white placeholder-slate-500 focus:border-[#15E7CA]'
                      : 'bg-white border-slate-200 text-slate-900 placeholder-slate-400 focus:border-[var(--brand-primary)]'
                  }`}
                />
              </div>

              {/* Category Pills */}
              <div className="flex items-center justify-center flex-wrap gap-2 pt-1">
                <button
                  type="button"
                  onClick={() => setSelectedCategory('ALL')}
                  className={`px-3.5 py-1.5 rounded-full text-xs font-semibold transition ${
                    selectedCategory === 'ALL'
                      ? 'bg-[var(--brand-primary)] text-[var(--on-brand-primary)] shadow-md'
                      : t.dark
                      ? 'bg-slate-900/60 border border-slate-800 text-slate-300 hover:bg-slate-800'
                      : 'bg-white border border-slate-200 text-slate-700 hover:bg-slate-50'
                  }`}
                >
                  All Topics
                </button>

                <button
                  type="button"
                  onClick={() => setSelectedCategory('otp')}
                  className={`px-3 py-1.5 rounded-full text-xs font-medium transition ${
                    selectedCategory === 'otp'
                      ? 'bg-[var(--brand-primary)] text-[var(--on-brand-primary)] shadow-md'
                      : t.dark
                      ? 'bg-slate-900/60 border border-slate-800 text-slate-300 hover:bg-slate-800'
                      : 'bg-white border border-slate-200 text-slate-700 hover:bg-slate-50'
                  }`}
                >
                  Completion code
                </button>

                <button
                  type="button"
                  onClick={() => setSelectedCategory('payments')}
                  className={`px-3 py-1.5 rounded-full text-xs font-medium transition ${
                    selectedCategory === 'payments'
                      ? 'bg-[var(--brand-primary)] text-[var(--on-brand-primary)] shadow-md'
                      : t.dark
                      ? 'bg-slate-900/60 border border-slate-800 text-slate-300 hover:bg-slate-800'
                      : 'bg-white border border-slate-200 text-slate-700 hover:bg-slate-50'
                  }`}
                >
                  Payments
                </button>

                <button
                  type="button"
                  onClick={() => setSelectedCategory('workers')}
                  className={`px-3 py-1.5 rounded-full text-xs font-medium transition ${
                    selectedCategory === 'workers'
                      ? 'bg-[var(--brand-primary)] text-[var(--on-brand-primary)] shadow-md'
                      : t.dark
                      ? 'bg-slate-900/60 border border-slate-800 text-slate-300 hover:bg-slate-800'
                      : 'bg-white border border-slate-200 text-slate-700 hover:bg-slate-50'
                  }`}
                >
                  For specialists
                </button>

                <button
                  type="button"
                  onClick={() => setSelectedCategory('corporate')}
                  className={`px-3 py-1.5 rounded-full text-xs font-medium transition ${
                    selectedCategory === 'corporate'
                      ? 'bg-[var(--brand-primary)] text-[var(--on-brand-primary)] shadow-md'
                      : t.dark
                      ? 'bg-slate-900/60 border border-slate-800 text-slate-300 hover:bg-slate-800'
                      : 'bg-white border border-slate-200 text-slate-700 hover:bg-slate-50'
                  }`}
                >
                  For businesses
                </button>
              </div>
            </div>
          </section>

          {/* Accordion List */}
          <section className="px-4 sm:px-6 lg:px-8">
            <div className="max-w-4xl mx-auto space-y-4">
              {filteredFaqs.length === 0 ? (
                <div className={`text-center py-12 rounded-2xl border ${t.railBorder} ${t.cardBg}`}>
                  <p className={`text-sm ${t.textSecondary}`}>
                    No matching questions found.
                  </p>
                </div>
              ) : (
                filteredFaqs.map((faq, index) => {
                  const isOpen = openIdx === index;
                  return (
                    <div
                      key={index}
                      className={`rounded-2xl border transition-all ${t.railBorder} ${t.cardBg} ${
                        isOpen ? 'shadow-md border-[#15E7CA]/40' : ''
                      }`}
                    >
                      <button
                        type="button"
                        onClick={() => setOpenIdx(isOpen ? null : index)}
                        className="w-full p-5 sm:p-6 text-left flex items-center justify-between gap-4 cursor-pointer"
                      >
                        <span className={`text-sm sm:text-base font-bold ${t.textPrimary}`}>
                          {faq.qEn}
                        </span>

                        <div
                          className={`h-7 w-7 rounded-full flex items-center justify-center shrink-0 transition-transform ${
                            isOpen ? 'bg-[var(--brand-primary)]/10 rotate-180' : 'bg-slate-100 dark:bg-slate-800'
                          }`}
                        >
                          <ChevronDown className="h-4 w-4 text-slate-500" />
                        </div>
                      </button>

                      {isOpen && (
                        <div
                          className={`px-5 sm:px-6 pb-6 text-base leading-relaxed border-t pt-4 ${t.railBorder} ${t.textSecondary}`}
                        >
                          {faq.aEn}
                        </div>
                      )}
                    </div>
                  );
                })
              )}
            </div>
          </section>

          {/* CTA Box */}
          <section className="px-4 sm:px-6 lg:px-8">
            <div className="max-w-4xl mx-auto">
              <div
                className={`rounded-3xl border p-8 sm:p-10 text-center space-y-4 ${t.railBorder} ${t.cardBg}`}
              >
                <h2 className={`text-xl sm:text-2xl font-bold ${t.textPrimary}`}>
                  Still have questions?
                </h2>
                <p className={`text-xs sm:text-sm max-w-lg mx-auto ${t.textSecondary}`}>
                  Call or message us and we will help.
                </p>
                <div className="pt-2 flex flex-wrap items-center justify-center gap-3">
                  <Link
                    href="/contact"
                    className="inline-flex items-center gap-2 px-5 py-2.5 rounded-full border border-slate-300 dark:border-slate-700 hover:bg-slate-100 dark:hover:bg-slate-800 text-xs font-semibold transition"
                    style={{ color: 'var(--text-primary)' }}
                  >
                    <span>Contact Us</span>
                  </Link>

                  <Link
                    href="/download"
                    className="inline-flex items-center gap-2 px-5 py-2.5 rounded-full bg-[var(--brand-primary)] hover:brightness-110 text-[var(--on-brand-primary)] text-xs font-semibold shadow-md transition"
                  >
                    <Smartphone className="h-4 w-4" />
                    <span>Get Mobile App</span>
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
