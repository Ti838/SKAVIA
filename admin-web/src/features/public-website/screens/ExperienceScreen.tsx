'use client';

import {
  ArrowRight,
  CheckCircle2,
  KeyRound,
  Lock,
  RotateCcw,
  Smartphone,
} from 'lucide-react';
import { HeroAtmosphere } from '../components/HeroAtmosphere';
import { PublicPageShell } from '../components/PublicPageShell';
import { SakugaLink } from '@/components/sakuga';

export function ExperienceScreen() {
  return (
    <PublicPageShell>
      {(t) => (
        <div className="space-y-16 pb-16 sm:pb-24">
          {/* Hero */}
          <section className="relative px-4 sm:px-6 lg:px-8 pt-6 pb-12 sm:pt-8 sm:pb-16 overflow-hidden">
            <HeroAtmosphere dark={t.dark} variant="subpage" />

            <div className="max-w-4xl mx-auto text-center space-y-4 relative z-10">
              <h1 className="font-heading font-extrabold text-3xl sm:text-5xl lg:text-6xl tracking-tight text-neutral-900 dark:text-white">
                Engineered for
                <span className="block mt-1 sm:mt-2 bg-gradient-to-r from-[#003399] via-[#06B6D4] to-[#15E7CA] bg-clip-text text-transparent">
                  Clear booking records.
                </span>
              </h1>

              <p className="mt-4 text-base sm:text-lg leading-relaxed max-w-2xl mx-auto text-neutral-600 dark:text-neutral-400">
                Use the app to submit a service request, follow the available booking status, and review payment records. Service availability and terms depend on the booking.
              </p>

              <div className="pt-2 flex flex-wrap items-center justify-center gap-4">
                <SakugaLink
                  href="/download"
                  className="inline-flex items-center gap-2 px-6 py-3 rounded-full text-xs sm:text-sm font-semibold text-white shadow-lg shadow-teal-900/20 bg-gradient-to-r from-[#003399] to-[#06B6D4] hover:from-[#002266] hover:to-[#0891b2] transition-all active:scale-[0.98]"
                >
                  <Smartphone className="h-4 w-4" />
                  <span>Download SKAVIA App</span>
                  <ArrowRight className="h-4 w-4" />
                </SakugaLink>

                <SakugaLink
                  href="/how-it-works"
                  className={`inline-flex items-center gap-2 px-6 py-3 rounded-full text-xs sm:text-sm font-semibold border transition-all active:scale-[0.98] ${
                    t.dark
                      ? 'border-slate-800 bg-slate-900/80 text-white hover:bg-slate-800'
                      : 'border-slate-300 bg-white text-slate-900 hover:bg-slate-50'
                  }`}
                >
                  <span>How It Works</span>
                </SakugaLink>
              </div>
            </div>
          </section>

          {/* 3 service workflow details */}
          <section className="px-4 sm:px-6 lg:px-8">
            <div className="max-w-6xl mx-auto grid grid-cols-1 md:grid-cols-3 gap-6">
              {/* Card 1: Handshake OTP */}
              <div className={`rounded-3xl border p-8 space-y-4 ${t.railBorder} ${t.cardBg} shadow-lg`}>
                <div className="p-3 rounded-2xl bg-teal-500/10 text-teal-400 w-fit">
                  <KeyRound className="h-6 w-6" />
                </div>
                <h3 className={`text-xl font-bold ${t.textPrimary}`}>
                  In-app confirmation flow
                </h3>
                <p className={`text-xs sm:text-sm leading-relaxed ${t.textSecondary}`}>
                  When a booking provides a confirmation code, follow the app instructions and share it only at the required service step.
                </p>
                <div className={`p-4 rounded-2xl border text-xs font-mono-code ${t.railBorder} ${t.surfaceBg}`}>
                  <span className="text-slate-400">Code display:</span>
                  <div className="text-sm font-semibold text-teal-400 mt-1">Generated for a real booking in the app</div>
                </div>
              </div>

              {/* Card 2: Payment status */}
              <div className={`rounded-3xl border p-8 space-y-4 ${t.railBorder} ${t.cardBg} shadow-lg`}>
                <div className="p-3 rounded-2xl bg-blue-500/10 text-[#3898EC] w-fit">
                  <Lock className="h-6 w-6" />
                </div>
                <h3 className={`text-xl font-bold ${t.textPrimary}`}>
                  Payment and settlement records
                </h3>
                <p className={`text-xs sm:text-sm leading-relaxed ${t.textSecondary}`}>
                  Online payment status is verified through the configured gateway. Commission and settlement values use the rate recorded for the booking.
                </p>
                <div className={`p-4 rounded-2xl border text-xs font-mono-code ${t.railBorder} ${t.surfaceBg}`}>
                  <span className="text-slate-400">Current default model:</span>
                  <div className="text-xs font-bold text-blue-500 mt-1">85% Specialist &bull; 15% Platform &bull; 0% Broker default</div>
                  <div className="text-[10px] text-slate-500 mt-1">An approved rule may change the rate for new bookings.</div>
                </div>
              </div>

              {/* Card 3: Support and dispute records */}
              <div className={`rounded-3xl border p-8 space-y-4 ${t.railBorder} ${t.cardBg} shadow-lg`}>
                <div className="p-3 rounded-2xl bg-amber-500/10 text-amber-400 w-fit">
                  <RotateCcw className="h-6 w-6" />
                </div>
                <h3 className={`text-xl font-bold ${t.textPrimary}`}>
                  Support and dispute review
                </h3>
                <p className={`text-xs sm:text-sm leading-relaxed ${t.textSecondary}`}>
                  Submit a support ticket through the app or call SKAVIA at 01779976858. Reports are reviewed under the applicable service and refund terms.
                </p>
                <div className={`p-4 rounded-2xl border text-xs font-mono-code ${t.railBorder} ${t.surfaceBg}`}>
                  <span className="text-slate-400">Accountability Policy:</span>
                  <div className="text-xs font-bold text-amber-500 mt-1">Audit Logged &bull; Maker-Checker Review</div>
                </div>
              </div>
            </div>
          </section>

          {/* Transparent Rate Guarantee */}
          <section className="px-4 sm:px-6 lg:px-8">
            <div className="max-w-5xl mx-auto">
              <div className={`rounded-3xl border p-8 sm:p-12 space-y-6 ${t.railBorder} ${t.cardBg}`}>
                <div className="max-w-2xl space-y-2">
                  <span className="text-xs font-mono-code uppercase tracking-wider text-[#3898EC] font-semibold">
                    HONEST PRICING CHARTER
                  </span>
                  <h2 className={`text-2xl sm:text-3xl font-extrabold ${t.textPrimary}`}>
                    Review the final price before work
                  </h2>
                  <p className={`text-sm sm:text-base leading-relaxed ${t.textSecondary}`}>
                    Catalog prices may be estimates. Confirm the final service scope, amount, and any additional costs before accepting the work.
                  </p>
                </div>

                <div className="grid grid-cols-1 sm:grid-cols-2 gap-4 pt-2">
                  <div className={`p-5 rounded-2xl border ${t.railBorder} ${t.surfaceBg} space-y-2`}>
                    <div className="flex items-center gap-2 text-teal-500 font-bold text-xs font-mono-code">
                      <CheckCircle2 className="h-4 w-4" />
                      <span>Payment and booking records</span>
                    </div>
                    <p className={`text-xs leading-relaxed ${t.textSecondary}`}>
                      Review the payment status and any receipt available for the booking.
                    </p>
                  </div>

                  <div className={`p-5 rounded-2xl border ${t.railBorder} ${t.surfaceBg} space-y-2`}>
                    <div className="flex items-center gap-2 text-teal-500 font-bold text-xs font-mono-code">
                      <CheckCircle2 className="h-4 w-4" />
                      <span>Support and dispute review</span>
                    </div>
                    <p className={`text-xs leading-relaxed ${t.textSecondary}`}>
                      Submit a support ticket in the app or call SKAVIA at 01779976858. Response times depend on operating capacity.
                    </p>
                  </div>
                </div>
              </div>
            </div>
          </section>
        </div>
      )}
    </PublicPageShell>
  );
}
