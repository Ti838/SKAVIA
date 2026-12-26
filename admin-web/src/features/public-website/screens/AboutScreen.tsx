'use client';

import Image from 'next/image';
import Link from 'next/link';
import {
  ArrowRight,
  BadgeCheck,
  Building2,
  ExternalLink,
  KeyRound,
  Lock,
  Phone,
  ShieldCheck,
  Smartphone,
} from 'lucide-react';
import { HeroAtmosphere } from '../components/HeroAtmosphere';
import { PublicPageShell } from '../components/PublicPageShell';
import { SakugaLink } from '@/components/sakuga';
import { SKAVIA_SUPPORT_PHONE_DISPLAY, SKAVIA_SUPPORT_PHONE_TEL } from '@/lib/public-contact';
import type { DbBranchRow } from '../data/services-catalog-data';

export function AboutScreen({ liveBranches = [] }: { liveBranches?: DbBranchRow[] }) {
  return (
    <PublicPageShell>
      {(t) => (
        <div className="space-y-20 pb-16 sm:pb-24">
          {/* Hero Section */}
          <section className="relative px-4 sm:px-6 lg:px-8 py-16 sm:py-20 overflow-hidden">
            <HeroAtmosphere dark={t.dark} variant="subpage" />

            <div className="max-w-[76rem] mx-auto space-y-4 relative z-10">
              <h1 className="font-heading font-extrabold text-[2.5rem] leading-[1.04] sm:text-6xl lg:text-[4.2rem] tracking-[-0.03em] max-w-4xl text-white">
                One place to book
                <span className="block mt-1 sm:mt-2 text-white">
                  skilled work in Bangladesh.
                </span>
              </h1>

              <p className="mt-4 text-base sm:text-lg leading-relaxed max-w-2xl text-blue-50">
                SKAVIA connects homes and businesses with skilled specialists, and keeps the request, price, payment and support for each job together.
              </p>

              <div className="pt-2 flex flex-wrap items-center gap-4">
                <SakugaLink
                  href="/download"
                  className="inline-flex items-center gap-2 min-h-14 px-7 rounded-2xl text-base font-bold text-[#04133F] bg-[#15E7CA] hover:bg-white transition-all active:scale-[0.98]"
                >
                  <Smartphone className="h-4 w-4" />
                  <span>Download Mobile App</span>
                  <ArrowRight className="h-4 w-4" />
                </SakugaLink>

                <SakugaLink
                  href="/services-catalog"
                  className={`inline-flex items-center gap-2 min-h-14 px-7 rounded-2xl text-base font-bold transition-all active:scale-[0.98] bg-[#04133F]/55 text-white hover:bg-[#04133F]`}
                >
                  <span>Explore Services Catalog</span>
                </SakugaLink>
              </div>
            </div>
          </section>

          {/* Core Philosophy: Single Accountability vs Broken Marketplaces */}
          <section className="px-4 sm:px-6 lg:px-8">
            <div className="max-w-[76rem] mx-auto">
              <div
                className={`space-y-10`}
              >
                <div className="max-w-2xl space-y-3">
                  <h2 className={`font-heading text-3xl sm:text-[2.6rem] leading-[1.1] tracking-tight font-extrabold ${t.textPrimary}`}>
                    Know who is coming, what it costs and who to call
                  </h2>
                  <p className={`text-lg leading-relaxed ${t.textSecondary}`}>
                    Finding a worker by word of mouth can leave you without a clear price or anyone to call when something goes wrong. SKAVIA keeps a record of every booking.
                  </p>
                </div>

                <div className="grid grid-cols-1 md:grid-cols-2 gap-6 pt-4">
                  <div
                    className={`rounded-2xl border p-6 space-y-4 ${
                      'border-transparent bg-[var(--bg-surface-subtle)]'
                    }`}
                  >
                    <div className="flex items-center gap-2 text-[var(--text-secondary)] font-bold text-sm font-heading">
                      <span>✕</span>
                      <span>Hiring on your own</span>
                    </div>
                    <ul className={`space-y-2.5 text-base leading-relaxed ${t.textSecondary}`}>
                      <li className="flex items-start gap-2">
                        <span className="text-[var(--text-secondary)] shrink-0">•</span>
                        <span>Hard to compare specialists.</span>
                      </li>
                      <li className="flex items-start gap-2">
                        <span className="text-[var(--text-secondary)] shrink-0">•</span>
                        <span>The price can change after work starts.</span>
                      </li>
                      <li className="flex items-start gap-2">
                        <span className="text-[var(--text-secondary)] shrink-0">•</span>
                        <span>No one to call if there is a problem.</span>
                      </li>
                      <li className="flex items-start gap-2">
                        <span className="text-[var(--text-secondary)] shrink-0">•</span>
                        <span>Hidden middleman fees.</span>
                      </li>
                    </ul>
                  </div>

                  <div
                    className={`rounded-2xl border p-6 space-y-4 ${
                      'border-transparent bg-[var(--bg-surface)]'
                    }`}
                  >
                    <div className="flex items-center gap-2 text-[var(--brand-primary)] font-bold text-sm font-heading">
                      <span>✓</span>
                      <span>Booking with SKAVIA</span>
                    </div>
                    <ul className={`space-y-2.5 text-base leading-relaxed ${t.textSecondary}`}>
                      <li className="flex items-start gap-2">
                        <span className="text-[var(--brand-primary)] shrink-0">•</span>
                        <span>Our team reviews specialist profiles and documents.</span>
                      </li>
                      <li className="flex items-start gap-2">
                        <span className="text-[var(--brand-primary)] shrink-0">•</span>
                        <span>You confirm the finished work with a private code.</span>
                      </li>
                      <li className="flex items-start gap-2">
                        <span className="text-[var(--brand-primary)] shrink-0">•</span>
                        <span>Online payments are checked with the payment provider.</span>
                      </li>
                      <li className="flex items-start gap-2">
                        <span className="text-[var(--brand-primary)] shrink-0">•</span>
                        <span>Specialists normally receive 85%. SKAVIA’s standard fee is 15%.</span>
                      </li>
                    </ul>
                  </div>
                </div>
              </div>
            </div>
          </section>

          {/* 4 Pillars of Trust */}
          <section className="px-4 sm:px-6 lg:px-8">
            <div className="max-w-[76rem] mx-auto space-y-8">
              <div className="text-center max-w-2xl mx-auto space-y-3">
                <h2 className={`font-heading text-3xl sm:text-[2.6rem] leading-[1.1] tracking-tight font-extrabold ${t.textPrimary}`}>
                  What you can expect
                </h2>
              </div>

              <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-6">
                <div className={`rounded-3xl border p-6 space-y-3 ${t.railBorder} ${t.cardBg}`}>
                  <div className="p-3 rounded-xl bg-blue-500/10 text-[var(--brand-primary)] w-fit">
                    <ShieldCheck className="h-6 w-6" />
                  </div>
                  <h3 className={`font-bold text-base ${t.textPrimary}`}>
                    Profile and document review
                  </h3>
                  <p className={`text-base leading-relaxed ${t.textSecondary}`}>
                    We review the information specialists give us. This is not a government identity check.
                  </p>
                </div>

                <div className={`rounded-3xl border p-6 space-y-3 ${t.railBorder} ${t.cardBg}`}>
                  <div className="p-3 rounded-xl bg-teal-500/10 text-[var(--brand-primary)] w-fit">
                    <KeyRound className="h-6 w-6" />
                  </div>
                  <h3 className={`font-bold text-base ${t.textPrimary}`}>
                    Completion code
                  </h3>
                  <p className={`text-base leading-relaxed ${t.textSecondary}`}>
                    Share your code only after you have checked the finished work. It releases the payment.
                  </p>
                </div>

                <div className={`rounded-3xl border p-6 space-y-3 ${t.railBorder} ${t.cardBg}`}>
                  <div className="p-3 rounded-xl bg-amber-500/10 text-[var(--brand-primary)] w-fit">
                    <Lock className="h-6 w-6" />
                  </div>
                  <h3 className={`font-bold text-base ${t.textPrimary}`}>
                    Clear fees
                  </h3>
                  <p className={`text-base leading-relaxed ${t.textSecondary}`}>
                    The fee is saved with each booking, so it does not change later.
                  </p>
                </div>

                <div className={`rounded-3xl border p-6 space-y-3 ${t.railBorder} ${t.cardBg}`}>
                  <div className="p-3 rounded-xl bg-indigo-500/10 text-[var(--brand-primary)] w-fit">
                    <BadgeCheck className="h-6 w-6" />
                  </div>
                  <h3 className={`font-bold text-base ${t.textPrimary}`}>
                    Support and disputes
                  </h3>
                  <p className={`text-base leading-relaxed ${t.textSecondary}`}>
                    Report a problem in the app or call 01779976858. Our team will review it.
                  </p>
                </div>
              </div>
            </div>
          </section>

          {/* Specialization Branches Overview */}
          <section className="px-4 sm:px-6 lg:px-8">
            <div className="max-w-[76rem] mx-auto space-y-8">
              <div className="flex flex-col sm:flex-row sm:items-end justify-between gap-4">
                <div className="space-y-2">
                  <h2 className={`font-heading text-3xl sm:text-[2.6rem] leading-[1.1] tracking-tight font-extrabold ${t.textPrimary}`}>
                    What we cover
                  </h2>
                </div>

                <Link
                  href="/services-catalog"
                  className="inline-flex items-center gap-1.5 text-base font-bold text-[var(--brand-primary)] dark:text-[var(--brand-primary)] hover:underline w-fit"
                >
                  <span>See all services</span>
                  <ArrowRight className="h-3.5 w-3.5" />
                </Link>
              </div>

              <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
                {liveBranches.length === 0 ? (
                  <p className="col-span-full text-sm text-slate-500">Our service branches will be listed here soon.</p>
                ) : liveBranches.map((branch) => (
                    <div
                      key={branch.branch_id}
                      className={`rounded-3xl border p-5 space-y-3 transition-all hover:border-[#15E7CA]/40 ${t.railBorder} ${t.cardBg}`}
                    >
                      <div className="flex h-10 w-10 items-center justify-center rounded-xl bg-blue-500/10 text-blue-600 dark:text-blue-300">
                        <Building2 className="h-5 w-5" />
                      </div>
                      <div>
                        <span className="text-[10px] font-heading font-bold text-slate-400">
                          {branch.code}
                        </span>
                        <h3 className={`font-heading font-extrabold text-xl tracking-tight ${t.textPrimary}`}>{branch.name}</h3>
                      </div>
                      <p className={`text-base leading-relaxed ${t.textSecondary}`}>{branch.description || 'No description has been added for this branch.'}</p>
                    </div>
                  ))}
              </div>
            </div>
          </section>

          {/* Headquarters & Central Operations */}
          <section className="px-4 sm:px-6 lg:px-8">
            <div className="max-w-[76rem] mx-auto">
              <div
                className={`rounded-3xl border p-8 sm:p-10 flex flex-col md:flex-row items-start md:items-center justify-between gap-6 ${t.railBorder} ${t.cardBg}`}
              >
                <div className="space-y-3 max-w-xl">
                  <div className="inline-flex items-center gap-2 text-xs font-heading text-[var(--brand-primary)]">
                    <Phone className="h-4 w-4" />
                    <span>Call us</span>
                  </div>
                  <h3 className={`text-xl sm:text-2xl font-bold ${t.textPrimary}`}>
                    {SKAVIA_SUPPORT_PHONE_DISPLAY}
                  </h3>
                  <p className={`text-base leading-relaxed ${t.textSecondary}`}>
                    Call us, or send a message and we will get back to you.
                  </p>
                </div>

                <div className="flex flex-col sm:flex-row items-center gap-3 shrink-0 w-full sm:w-auto">
                  <a
                    href={`tel:${SKAVIA_SUPPORT_PHONE_TEL}`}
                    className="w-full sm:w-auto inline-flex items-center justify-center gap-2 px-5 py-2.5 rounded-xl bg-[var(--brand-primary)] text-[var(--on-brand-primary)] text-xs font-semibold shadow-md transition hover:brightness-110"
                  >
                    <Phone className="h-4 w-4" />
                    <span>Call SKAVIA</span>
                  </a>
                  <Link
                    href="/contact"
                    className="w-full sm:w-auto inline-flex items-center justify-center gap-2 px-5 py-2.5 rounded-xl border border-slate-300 dark:border-slate-700 hover:bg-slate-100 dark:hover:bg-slate-800 text-xs font-semibold transition"
                    style={{ color: 'var(--text-primary)' }}
                  >
                    <span>Send a message</span>
                  </Link>

                  <Link
                    href="/download"
                    className="w-full sm:w-auto inline-flex items-center justify-center gap-2 px-5 py-2.5 rounded-xl bg-[var(--brand-primary)] hover:brightness-110 text-[var(--on-brand-primary)] text-xs font-semibold shadow-md transition"
                  >
                    <Smartphone className="h-4 w-4" />
                    <span>Get Mobile App</span>
                  </Link>
                </div>
              </div>
            </div>
          </section>

          {/* Parent Technology House: BITA STUDIO */}
          <section className="px-4 sm:px-6 lg:px-8">
            <div className="max-w-[76rem] mx-auto">
              <div
                className={`rounded-3xl border p-8 sm:p-10 flex flex-col md:flex-row items-start md:items-center justify-between gap-6 ${t.railBorder} ${t.cardBg}`}
              >
                <div className="flex flex-col sm:flex-row items-start sm:items-center gap-5">
                  <div className="h-16 w-16 sm:h-20 sm:w-20 rounded-2xl bg-neutral-100 dark:bg-[var(--bg-surface-subtle)] border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] flex items-center justify-center p-2 shrink-0 shadow-sm">
                    <Image
                      src="/images/bita-studio-logo.png"
                      alt="BITA STUDIO"
                      width={80}
                      height={80}
                      className="h-full w-full object-contain"
                    />
                  </div>
                  <div className="space-y-1.5 max-w-xl">
                    <div className="inline-flex items-center gap-2 text-xs font-heading text-blue-500 font-semibold">
                      <span>Who builds SKAVIA</span>
                    </div>
                    <h3 className={`text-xl sm:text-2xl font-bold ${t.textPrimary}`}>
                      A Product of BITA STUDIO
                    </h3>
                    <p className={`text-base leading-relaxed ${t.textSecondary}`}>
                      SKAVIA is designed and built by BITA STUDIO.
                    </p>
                  </div>
                </div>

                <div className="shrink-0 w-full md:w-auto">
                  <a
                    href="https://bita-studio.vercel.app/"
                    target="_blank"
                    rel="noopener noreferrer"
                    className="w-full md:w-auto inline-flex items-center justify-center gap-2 px-5 py-2.5 rounded-xl border border-blue-500/30 hover:border-blue-500 bg-blue-50/50 dark:bg-blue-950/30 hover:bg-blue-100 dark:hover:bg-blue-900/40 text-blue-600 dark:text-blue-300 text-xs font-semibold shadow-xs transition"
                  >
                    <span>Visit BITA STUDIO</span>
                    <ExternalLink className="h-3.5 w-3.5" />
                  </a>
                </div>
              </div>
            </div>
          </section>
        </div>
      )}
    </PublicPageShell>
  );
}
