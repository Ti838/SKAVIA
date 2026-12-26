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
          <section className="relative px-4 sm:px-6 lg:px-8 py-16 sm:py-20 overflow-hidden">
            <HeroAtmosphere dark={t.dark} variant="subpage" />

            <div className="max-w-6xl mx-auto space-y-4 relative z-10">
              <h1 className="font-heading font-bold text-3xl sm:text-5xl lg:text-5xl tracking-tight max-w-4xl text-white">
                Your money and your job,
                <span className="block mt-1 sm:mt-2 text-white">
                  on record.
                </span>
              </h1>

              <p className="mt-4 text-base sm:text-lg leading-relaxed max-w-2xl text-blue-100">
                Every booking keeps its price, messages, payment and status in one place, so you can always check what was agreed.
              </p>

              <div className="pt-2 flex flex-wrap items-center gap-4">
                <SakugaLink
                  href="/download"
                  className="inline-flex items-center gap-2 px-6 py-3 rounded-xl text-xs sm:text-sm font-semibold text-[#003399] bg-white hover:bg-blue-50 transition-all active:scale-[0.98]"
                >
                  <Smartphone className="h-4 w-4" />
                  <span>Download SKAVIA App</span>
                  <ArrowRight className="h-4 w-4" />
                </SakugaLink>

                <SakugaLink
                  href="/how-it-works"
                  className={`inline-flex items-center gap-2 px-6 py-3 rounded-xl text-xs sm:text-sm font-semibold border transition-all active:scale-[0.98] border-white/40 text-white hover:bg-white/10`}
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
              <div className={`rounded-2xl border p-8 space-y-4 ${t.railBorder} ${t.cardBg} shadow-sm`}>
                <div className="p-3 rounded-2xl bg-teal-500/10 text-teal-400 w-fit">
                  <KeyRound className="h-6 w-6" />
                </div>
                <h3 className={`text-xl font-bold ${t.textPrimary}`}>
                  You confirm the work
                </h3>
                <p className={`text-xs sm:text-sm leading-relaxed ${t.textSecondary}`}>
                  Each booking has a private code. Share it only after you have checked the finished work, because it releases the payment.
                </p>
                <div className={`p-4 rounded-2xl border text-xs font-mono-code ${t.railBorder} ${t.surfaceBg}`}>
                  <span className="text-slate-400">Where to find it</span>
                  <div className="text-sm font-semibold text-teal-400 mt-1">On your booking in the app</div>
                </div>
              </div>

              {/* Card 2: Payment status */}
              <div className={`rounded-2xl border p-8 space-y-4 ${t.railBorder} ${t.cardBg} shadow-sm`}>
                <div className="p-3 rounded-2xl bg-blue-500/10 text-[#3898EC] w-fit">
                  <Lock className="h-6 w-6" />
                </div>
                <h3 className={`text-xl font-bold ${t.textPrimary}`}>
                  Your payment is held
                </h3>
                <p className={`text-xs sm:text-sm leading-relaxed ${t.textSecondary}`}>
                  Online payments are checked with the payment provider and held until you confirm the work.
                </p>
                <div className={`p-4 rounded-2xl border text-xs font-mono-code ${t.railBorder} ${t.surfaceBg}`}>
                  <span className="text-slate-400">Standard split</span>
                  <div className="text-xs font-bold text-blue-500 mt-1">85% to the specialist, 15% to SKAVIA</div>
                  <div className="text-[10px] text-slate-500 mt-1">The rate is saved with each booking.</div>
                </div>
              </div>

              {/* Card 3: Support and dispute records */}
              <div className={`rounded-2xl border p-8 space-y-4 ${t.railBorder} ${t.cardBg} shadow-sm`}>
                <div className="p-3 rounded-2xl bg-amber-500/10 text-amber-400 w-fit">
                  <RotateCcw className="h-6 w-6" />
                </div>
                <h3 className={`text-xl font-bold ${t.textPrimary}`}>
                  Help when something is wrong
                </h3>
                <p className={`text-xs sm:text-sm leading-relaxed ${t.textSecondary}`}>
                  Report a problem from the booking in the app, or call 01779976858.
                </p>
                <div className={`p-4 rounded-2xl border text-xs font-mono-code ${t.railBorder} ${t.surfaceBg}`}>
                  <span className="text-slate-400">Refunds</span>
                  <div className="text-xs font-bold text-amber-500 mt-1">Reviewed by our finance team</div>
                </div>
              </div>
            </div>
          </section>

          {/* Transparent Rate Guarantee */}
          <section className="px-4 sm:px-6 lg:px-8">
            <div className="max-w-5xl mx-auto">
              <div className={`rounded-2xl border p-8 sm:p-12 space-y-6 ${t.railBorder} ${t.cardBg}`}>
                <div className="max-w-2xl space-y-2">
                  <span className="text-xs font-medium text-[var(--brand-primary)] font-semibold">
                    Pricing
                  </span>
                  <h2 className={`text-2xl sm:text-3xl font-extrabold ${t.textPrimary}`}>
                    Review the final price before work
                  </h2>
                  <p className={`text-sm sm:text-base leading-relaxed ${t.textSecondary}`}>
                    Listed prices can be estimates. Agree the work, the parts and the final price in chat before you accept.
                  </p>
                </div>

                <div className="grid grid-cols-1 sm:grid-cols-2 gap-4 pt-2">
                  <div className={`p-5 rounded-2xl border ${t.railBorder} ${t.surfaceBg} space-y-2`}>
                    <div className="flex items-center gap-2 text-teal-500 font-bold text-xs font-mono-code">
                      <CheckCircle2 className="h-4 w-4" />
                      <span>Payment records</span>
                    </div>
                    <p className={`text-xs leading-relaxed ${t.textSecondary}`}>
                      See the payment status and receipt for each booking in the app.
                    </p>
                  </div>

                  <div className={`p-5 rounded-2xl border ${t.railBorder} ${t.surfaceBg} space-y-2`}>
                    <div className="flex items-center gap-2 text-teal-500 font-bold text-xs font-mono-code">
                      <CheckCircle2 className="h-4 w-4" />
                      <span>Support</span>
                    </div>
                    <p className={`text-xs leading-relaxed ${t.textSecondary}`}>
                      Send a message in the app or call 01779976858. How soon we answer depends on how busy we are.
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
