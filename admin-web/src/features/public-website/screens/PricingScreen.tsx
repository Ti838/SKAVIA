'use client';

import { useState } from 'react';
import { ArrowRight, Calculator, CheckCircle2, ShieldCheck, Smartphone } from 'lucide-react';
import { HeroAtmosphere } from '../components/HeroAtmosphere';
import { PublicPageShell } from '../components/PublicPageShell';
import { SakugaLink } from '@/components/sakuga';

export function PricingScreen({
  platformFeePercent = 15,
  workerSharePercent = 85,
}: {
  platformFeePercent?: number;
  workerSharePercent?: number;
}) {
  const [quoteBdt, setQuoteBdt] = useState<number>(5000);
  const safeQuote = Number.isFinite(quoteBdt) && quoteBdt > 0 ? quoteBdt : 0;
  const platformFee = Math.round(safeQuote * (platformFeePercent / 100));
  const workerPool = safeQuote - platformFee;

  return (
    <PublicPageShell>
      {(t) => (
        <div className="space-y-16 pb-16 sm:pb-24">
          <section className="relative px-4 sm:px-6 lg:px-8 py-16 sm:py-20 overflow-hidden">
            <HeroAtmosphere dark={t.dark} variant="subpage" />

            <div className="max-w-6xl mx-auto space-y-4 relative z-10">
              <h1 className="font-heading font-bold text-3xl sm:text-5xl lg:text-5xl tracking-tight max-w-4xl text-white">
                Pricing &amp; Platform Fees
                <span className="block mt-1 sm:mt-2 text-white">
                  with nothing added on top.
                </span>
              </h1>
              <p className="mt-4 text-base sm:text-lg leading-relaxed max-w-2xl text-blue-100">
                You pay the price you agreed in chat. Our standard fee of {platformFeePercent}% comes out of that price, and {workerSharePercent}% goes to the specialist.
              </p>
            </div>
          </section>

          <section className="px-4 sm:px-6 lg:px-8">
            <div className="max-w-5xl mx-auto grid grid-cols-1 md:grid-cols-3 gap-6">
              <div className={`rounded-2xl border p-7 space-y-2 ${t.railBorder} ${t.cardBg}`}>
                <span className="text-xs font-medium text-teal-500 font-bold">Extra charge for you</span>
                <div className={`text-4xl font-extrabold ${t.textPrimary}`}>0%</div>
                <p className={`text-xs leading-relaxed ${t.textSecondary}`}>
                  No hidden booking fee on top of your agreed quote. What you approve in chat is what you pay.
                </p>
              </div>
              <div className={`rounded-2xl border p-7 space-y-2 ${t.railBorder} ${t.cardBg}`}>
                <span className="text-xs font-medium text-[var(--brand-primary)] font-bold">For the specialist</span>
                <div className={`text-4xl font-extrabold ${t.textPrimary}`}>{workerSharePercent}%</div>
                <p className={`text-xs leading-relaxed ${t.textSecondary}`}>
                  Goes to the specialist or team after you confirm the finished work.
                </p>
              </div>
              <div className={`rounded-2xl border p-7 space-y-2 ${t.railBorder} ${t.cardBg}`}>
                <span className="text-xs font-medium text-indigo-400 font-bold">SKAVIA Platform Share</span>
                <div className={`text-4xl font-extrabold ${t.textPrimary}`}>{platformFeePercent}%</div>
                <p className={`text-xs leading-relaxed ${t.textSecondary}`}>
                  Covers escrow governance, SSLCommerz gateway processing, dispute resolution, and 24/7 support.
                </p>
              </div>
            </div>
          </section>

          <section className="px-4 sm:px-6 lg:px-8">
            <div className={`max-w-3xl mx-auto rounded-2xl border p-8 sm:p-10 space-y-6 ${t.railBorder} ${t.cardBg} shadow-sm`}>
              <div className="flex items-center gap-3">
                <div className="h-10 w-10 rounded-xl bg-[#3898EC]/15 text-[#3898EC] flex items-center justify-center">
                  <Calculator className="h-5 w-5" />
                </div>
                <div>
                  <h2 className={`text-xl font-bold ${t.textPrimary}`}>Interactive Quote Split Calculator</h2>
                  <p className={`text-xs ${t.textSecondary}`}>Test any agreed booking amount in BDT</p>
                </div>
              </div>

              <div className="space-y-2">
                <label htmlFor="quote-bdt-input" className={`block text-xs font-semibold uppercase tracking-wider ${t.textSecondary}`}>
                  Agreed Booking Amount (BDT)
                </label>
                <input
                  id="quote-bdt-input"
                  type="number"
                  min={100}
                  step={100}
                  value={quoteBdt}
                  onChange={(e) => setQuoteBdt(Number(e.target.value))}
                  className={`w-full rounded-xl border px-4 py-3 text-lg font-bold outline-none focus:ring-2 focus:ring-[#3898EC] ${t.railBorder} ${t.surfaceBg} ${t.textPrimary}`}
                />
              </div>

              <div className="grid grid-cols-1 sm:grid-cols-3 gap-4 pt-2">
                <div className={`rounded-2xl border p-4 ${t.railBorder} ${t.surfaceBg}`}>
                  <div className={`text-xs ${t.textSecondary}`}>Client Pays Total</div>
                  <div className={`text-xl font-extrabold mt-1 ${t.textPrimary}`}>৳{safeQuote.toLocaleString()}</div>
                </div>
                <div className={`rounded-2xl border p-4 ${t.railBorder} ${t.surfaceBg}`}>
                  <div className={`text-xs ${t.textSecondary}`}>Specialist Pool ({workerSharePercent}%)</div>
                  <div className="text-xl font-extrabold mt-1 text-teal-500">৳{workerPool.toLocaleString()}</div>
                </div>
                <div className={`rounded-2xl border p-4 ${t.railBorder} ${t.surfaceBg}`}>
                  <div className={`text-xs ${t.textSecondary}`}>Platform Fee ({platformFeePercent}%)</div>
                  <div className="text-xl font-extrabold mt-1 text-[#3898EC]">৳{platformFee.toLocaleString()}</div>
                </div>
              </div>

              <div className={`flex flex-wrap items-center justify-between gap-4 pt-4 border-t ${t.railBorder}`}>
                <div className={`flex items-center gap-2 text-xs ${t.textSecondary}`}>
                  <ShieldCheck className="h-4 w-4 text-teal-500" />
                  <span>Payment is released after you confirm the work</span>
                </div>
                <SakugaLink
                  href="/download"
                  className="inline-flex items-center gap-2 px-5 py-2.5 rounded-full text-xs font-semibold text-[var(--on-brand-primary)] bg-[var(--brand-primary)] hover:brightness-110 hover:brightness-110 transition-all"
                >
                  <Smartphone className="h-4 w-4" />
                  <span>Get Started in App</span>
                  <ArrowRight className="h-3.5 w-3.5" />
                </SakugaLink>
              </div>
            </div>
          </section>

          <section className="px-4 sm:px-6 lg:px-8">
            <div className="max-w-4xl mx-auto grid grid-cols-1 sm:grid-cols-2 gap-4">
              {[
                'Structured quote proposal & counter-offer log inside booking chat',
                'SSLCommerz server-verified escrow checkout (bKash, Nagad, Cards)',
                'You confirm the finished work with a private code',
                'Downloadable PDF invoices & QR-verifiable receipts for every payment',
              ].map((point) => (
                <div key={point} className={`flex items-start gap-3 rounded-2xl border p-4 ${t.railBorder} ${t.cardBg}`}>
                  <CheckCircle2 className="h-5 w-5 text-teal-500 shrink-0 mt-0.5" />
                  <span className={`text-xs sm:text-sm ${t.textSecondary}`}>{point}</span>
                </div>
              ))}
            </div>
          </section>
        </div>
      )}
    </PublicPageShell>
  );
}
