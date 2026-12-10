'use client';

import { useState } from 'react';
import Link from 'next/link';
import {
  ArrowRight,
  BadgeCheck,
  Check,
  ChevronDown,
  Copy,
  Download,
  Hammer,
  HelpCircle,
  KeyRound,
  Mail,
  MapPin,
  Phone,
  ShieldCheck,
} from 'lucide-react';
import { useSakugaToast } from '@/components/sakuga';
import { formatBytes } from '@/lib/formatters';
import { SKAVIA_SUPPORT_PHONE_DISPLAY, SKAVIA_SUPPORT_PHONE_TEL } from '@/lib/public-contact';
import { SmartphoneDeviceMockup } from './SmartphoneDeviceMockup';
import { DeviceCompatibilityCard } from './components/DeviceCompatibilityCard';
import { HeroAtmosphere } from './components/HeroAtmosphere';
import { useDeviceDetection } from './hooks/use-device-detection';
import {
  getFaqItems,
  getMobileFeatures,
  getWorkerOnboardingSteps,
  type DistributionInfo,
  type PublicThemeTokens,
} from './public-site-data';

export function WorkerAndFeaturesSection({ t }: { t: PublicThemeTokens }) {
  const onboardingSteps = getWorkerOnboardingSteps(false);
  const mobileFeatures = getMobileFeatures(false);

  return (
    <section id="workers" className={`relative border-b ${t.railBorder} py-20 px-4 sm:px-6 lg:px-8 overflow-hidden scroll-mt-20`}>
      {/* Seamless Ambient Lighting with no sharp bounding borders */}
      <div 
        suppressHydrationWarning
        className="absolute inset-0 pointer-events-none select-none overflow-hidden" 
        style={{
          backgroundImage: t.dark
            ? 'radial-gradient(ellipse 65% 50% at 0% 50%, rgba(0, 51, 153, 0.18) 0%, rgba(21, 231, 202, 0.05) 50%, transparent 100%)'
            : 'radial-gradient(ellipse 65% 50% at 0% 50%, rgba(0, 51, 153, 0.05) 0%, rgba(56, 152, 236, 0.03) 50%, transparent 100%)'
        }}
        aria-hidden="true"
      />

      <div className="max-w-7xl mx-auto space-y-12 relative z-10">
        {/* Section Header */}
        <div className="text-center max-w-3xl mx-auto space-y-4">
          <div
            className={`inline-flex items-center gap-2 px-3.5 py-1 rounded-full border text-xs font-mono-code ${
              t.dark
                ? 'border-cyan-400/25 bg-cyan-500/10 text-cyan-300'
                : 'border-sky-300 bg-sky-50 text-sky-700'
            }`}
          >
            <span className={`w-1.5 h-1.5 rounded-full ${t.dark ? 'bg-cyan-400' : 'bg-sky-600'} animate-pulse`} />
            <span>SKILLED SPECIALISTS &middot; TRANSPARENT SETTLEMENTS</span>
          </div>

          <h2 className={`text-3xl sm:text-4xl lg:text-5xl font-extrabold tracking-tight ${t.textPrimary}`}>
            Empowering Skilled Field Specialists
          </h2>

          <p className={`text-base sm:text-lg max-w-2xl mx-auto leading-relaxed ${t.textSecondary}`}>
            SKAVIA records the approved commission rule against each booking. Specialist earnings and payout requests follow the recorded booking terms and finance review.
          </p>
        </div>

        {/* 4-Step Specialist Onboarding Cards */}
        <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-6">
          {onboardingSteps.map((item, idx) => (
            <div
              key={idx}
              className={`p-6 rounded-2xl border ${t.railBorder} ${t.cardBg} space-y-3 shadow-sm`}
            >
              <span className="text-xl font-bold font-mono-code text-[var(--brand-primary)] dark:text-[#15E7CA]">
                {item.step}
              </span>
              <p className={`text-xs leading-relaxed ${t.textSecondary}`}>{item.detail}</p>
            </div>
          ))}
        </div>

        {/* Unified Dual App Mode Highlights */}
        <div className="pt-8">
          <div className="max-w-3xl mx-auto text-center space-y-3 mb-10">
            <span className="text-xs font-mono-code uppercase tracking-wider text-[#3898EC] font-bold">
              UNIFIED MOBILE ARCHITECTURE
            </span>
            <h3 className={`text-2xl sm:text-3xl font-bold ${t.textPrimary}`}>
              One App. Dual Client &amp; Specialist Modes.
            </h3>
            <p className={`text-xs sm:text-sm leading-relaxed ${t.textSecondary}`}>
              One app can provide client and specialist workflows. Available actions depend on your account role and app release.
            </p>
          </div>

          <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4 max-w-5xl mx-auto">
            {mobileFeatures.map((feat) => {
              const Icon = feat.icon;
              return (
                <div
                  key={feat.title}
                  className={`p-5 rounded-2xl border transition-all ${t.railBorder} ${t.surfaceBg} hover:border-[#3898EC]/50 hover:shadow-lg hover:shadow-blue-500/5 group`}
                >
                  <div className="h-9 w-9 rounded-xl bg-blue-500/10 dark:bg-cyan-500/10 border border-blue-500/20 dark:border-cyan-500/20 flex items-center justify-center mb-3 text-[var(--brand-primary)] dark:text-[#15E7CA] group-hover:scale-105 transition-transform">
                    <Icon className="h-4 w-4" />
                  </div>
                  <h4 className={`text-sm font-semibold ${t.textPrimary}`}>
                    {feat.title}
                  </h4>
                  <p className={`text-xs mt-1.5 leading-relaxed ${t.textSecondary}`}>
                    {feat.desc}
                  </p>
                </div>
              );
            })}
          </div>

          {/* Verification & Trust Callout */}
          <div className={`mt-8 max-w-2xl mx-auto p-4 rounded-2xl border ${t.railBorder} ${t.subtleCardBg} flex items-center gap-3.5`}>
            <div className="p-2 rounded-xl bg-emerald-500/10 text-emerald-500 shrink-0">
              <ShieldCheck className="h-5 w-5" />
            </div>
            <p className={`text-xs leading-relaxed ${t.textSecondary}`}>
              Specialist profiles and submitted documents are reviewed through SKAVIA&apos;s admin workflow. Government identity checks or trade certifications are only represented when independently verified and recorded.
            </p>
          </div>
        </div>
      </div>
    </section>
  );
}

export function DownloadSection({
  t,
  distribution,
}: {
  t: PublicThemeTokens;
  distribution: DistributionInfo;
}) {
  const [copiedSha, setCopiedSha] = useState(false);
  const [shaExpanded, setShaExpanded] = useState(false);
  const [notesExpanded, setNotesExpanded] = useState(false);
  const { showToast } = useSakugaToast();

  const isAndroidPublished = Boolean(
    distribution.android.published && distribution.android.apkUrl
  );
  const primaryApkUrl = distribution.android.apkUrl || '';
  const sha256 = distribution.android.sha256Checksum || '';
  const version = distribution.android.version ?? 'Pending';

  const publishedDateLabel = distribution.android.publishedAt
    ? new Intl.DateTimeFormat('en-GB', { dateStyle: 'medium', timeZone: 'UTC' }).format(
        new Date(distribution.android.publishedAt)
      )
    : 'Publication date unavailable';

  const apkSizeLabel =
    distribution.android.fileSizeBytes && distribution.android.fileSizeBytes > 0
      ? formatBytes(distribution.android.fileSizeBytes, 1)
      : 'Size unavailable';
  const telemetry = useDeviceDetection(distribution.android.minSdkVersion ?? null);

  const handleCopySha = async () => {
    try {
      await navigator.clipboard.writeText(sha256);
      setCopiedSha(true);
      showToast('SHA-256 checksum copied to clipboard', 'success');
      setTimeout(() => setCopiedSha(false), 2500);
    } catch {
      showToast('Unable to copy to clipboard', 'info');
    }
  };

  return (
    <section id="download" className={`relative border-b ${t.railBorder} py-20 px-4 sm:px-6 lg:px-8 overflow-hidden scroll-mt-20`}>
      {/* Seamless Multi-Layered Atmosphere with Zero Banding */}
      <HeroAtmosphere dark={t.dark} variant="subpage" />

      {/* Centered Modern Header */}
      <div className="max-w-3xl mx-auto text-center mb-12 relative z-10 space-y-4">
        <div
          className={`inline-flex items-center gap-2 px-3.5 py-1 rounded-full border text-xs font-mono-code ${
            t.dark
              ? 'border-cyan-400/25 bg-cyan-500/10 text-cyan-300'
              : 'border-sky-300 bg-sky-50 text-sky-700'
          }`}
        >
          <span
            className={`w-1.5 h-1.5 rounded-full ${
              t.dark ? 'bg-cyan-400' : 'bg-sky-600'
            } animate-pulse`}
          />
          <span>{isAndroidPublished ? 'CURRENT ANDROID RELEASE' : 'ANDROID RELEASE STATUS'}</span>
        </div>
        <h2 className={`text-3xl sm:text-4xl lg:text-5xl font-extrabold tracking-tight ${t.textPrimary}`}>
          Download SKAVIA for Android
        </h2>
        <p className={`text-base sm:text-lg max-w-xl mx-auto leading-relaxed ${t.textSecondary}`}>
          Browse available services, submit a request, and follow the booking information shown in the app. Availability depends on current operations.
        </p>
      </div>

      <div className="max-w-7xl mx-auto relative z-10">
        <div className="grid grid-cols-1 lg:grid-cols-12 gap-8 lg:gap-12 items-center">
          {/* Left Column: Direct Download Actions & Technical Verification */}
          <div className="lg:col-span-7 space-y-6">
            {/* Real-time Hardware, Network & OS Compatibility Assessment */}
            <DeviceCompatibilityCard
              telemetry={telemetry}
              distribution={distribution}
              t={t}
            />

            <div className={`rounded-3xl border p-6 sm:p-8 ${t.railBorder} ${t.cardBg} backdrop-blur-md shadow-xl space-y-6`}>
              <div className="flex items-center justify-between gap-3 flex-wrap">
                <div className="flex items-center gap-2.5">
                  <span
                    className={`rounded-full px-3 py-1 text-xs font-bold ${
                      t.dark
                        ? 'bg-emerald-500/15 text-emerald-400 border border-emerald-500/30'
                        : 'bg-emerald-50 text-emerald-700 border border-emerald-300'
                    }`}
                  >
                    {isAndroidPublished ? `v${version}` : 'No release listed'}
                  </span>
                  <span suppressHydrationWarning className={`text-xs ${t.textMuted}`}>
                    {publishedDateLabel}
                  </span>
                </div>
                <span className="text-xs font-mono-code px-2.5 py-0.5 rounded-full border border-blue-500/20 bg-blue-500/5 text-[#3898EC]">
                  APK size: {apkSizeLabel}
                </span>
              </div>

              <p className={`text-sm leading-relaxed ${t.textSecondary}`}>
                Review the published build and its release details before installing. Android decides whether the APK is compatible with your device.
              </p>

              {/* Primary Download Button with Auto-Recommendation Highlighting */}
              <div className="flex flex-col sm:flex-row items-stretch sm:items-center gap-4">
                {/* Current Android APK */}
                <div className="relative flex-1">
                  {isAndroidPublished ? (
                    <a
                      href={primaryApkUrl}
                      download={distribution.android.fileName || 'skavia-latest.apk'}
                      className="w-full inline-flex items-center justify-center gap-2.5 px-6 py-4 rounded-2xl bg-gradient-to-r from-[#003399] to-[#1D4ED8] hover:from-[#002266] hover:to-[#1e40af] text-white font-semibold text-sm shadow-xl shadow-blue-900/30 transition-all text-center hover:scale-[1.01]"
                    >
                      <Download className="h-4 w-4 shrink-0" />
                      <span>Download Android APK ({apkSizeLabel})</span>
                    </a>
                  ) : (
                    <p className={`rounded-2xl border p-4 text-sm ${t.railBorder} ${t.textSecondary}`}>
                      No Android release is currently listed for download.
                    </p>
                  )}
                </div>

              </div>

              {/* Security Trust Badges */}
              <div className="flex items-center gap-4 text-xs pt-1 flex-wrap">
                <div className="flex items-center gap-1.5 text-emerald-500">
                  <ShieldCheck className="h-4 w-4" />
                  <span className="font-semibold">
                    {sha256 ? 'SHA-256 checksum available' : 'Checksum unavailable for this release'}
                  </span>
                </div>
                <span className={t.textMuted}>&bull;</span>
                <span className={t.textMuted}>
                  {distribution.android.minSdkVersion
                    ? `Minimum Android API ${distribution.android.minSdkVersion}`
                    : 'Android compatibility depends on this build'}
                </span>
              </div>

              {/* SHA-256 Checksum Accordion */}
              <div className={`pt-4 border-t ${t.railBorder} space-y-3`}>
                <div className="flex items-center justify-between">
                  <button
                    type="button"
                    onClick={() => setShaExpanded(!shaExpanded)}
                    className={`flex items-center gap-1.5 text-xs font-mono-code ${t.textSecondary} hover:${t.textPrimary}`}
                  >
                    <span>APK file SHA-256</span>
                    <ChevronDown
                      className={`h-3.5 w-3.5 transition-transform ${shaExpanded ? 'rotate-180' : ''}`}
                    />
                  </button>

                  <button
                    type="button"
                    onClick={handleCopySha}
                    disabled={!sha256}
                    className={`flex items-center gap-1 px-2.5 py-1 rounded-md text-xs font-mono-code transition-all ${
                      copiedSha
                        ? 'bg-emerald-500/10 text-emerald-400 border border-emerald-500/30'
                        : `${t.surfaceBg} ${t.textSecondary} border ${t.railBorder} hover:${t.textPrimary}`
                    }`}
                  >
                    {copiedSha ? (
                      <>
                        <Check className="h-3 w-3 text-emerald-400" />
                        <span>Copied!</span>
                      </>
                    ) : (
                      <>
                        <Copy className="h-3 w-3" />
                        <span>Copy Checksum</span>
                      </>
                    )}
                  </button>
                </div>

                {shaExpanded && sha256 && (
                  <div className={`p-3 rounded-lg border font-mono-code text-[11px] break-all select-all ${t.railBorder} ${t.surfaceBg} text-[#15E7CA]`}>
                    {sha256}
                  </div>
                )}

                {/* Release Notes Accordion */}
                <div className="pt-1">
                  <button
                    type="button"
                    onClick={() => setNotesExpanded(!notesExpanded)}
                    className={`flex items-center gap-1.5 text-xs ${t.textSecondary} hover:${t.textPrimary}`}
                  >
                    <span>View Release Notes</span>
                    <ChevronDown
                      className={`h-3.5 w-3.5 transition-transform ${notesExpanded ? 'rotate-180' : ''}`}
                    />
                  </button>
                  {notesExpanded && (
                    <p className={`mt-2 whitespace-pre-wrap leading-relaxed text-xs p-3 rounded-lg border ${t.railBorder} ${t.surfaceBg} ${t.textSecondary}`}>
                      {distribution.android.releaseNotes ??
                        `SKAVIA Android release v${version} (${apkSizeLabel}). Review the features and release details in the installed app.`}
                    </p>
                  )}
                </div>
              </div>
            </div>

            {/* 3 Core Accountability Badges */}
            <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
              <div className={`rounded-2xl border p-4 ${t.railBorder} ${t.cardBg} backdrop-blur-md`}>
                <div className="flex items-center gap-2 mb-1.5">
                  <MapPin className="h-4 w-4 text-[#3898EC]" />
                  <p className={`text-xs font-bold ${t.textPrimary}`}>
                    Location-aware assignment
                  </p>
                </div>
                <p className={`text-[11px] leading-relaxed ${t.textSecondary}`}>
                  Service location may be used where assignment features are enabled.
                </p>
              </div>

              <div className={`rounded-2xl border p-4 ${t.railBorder} ${t.cardBg} backdrop-blur-md`}>
                <div className="flex items-center gap-2 mb-1.5">
                  <KeyRound className="h-4 w-4 text-[#15E7CA]" />
                  <p className={`text-xs font-bold ${t.textPrimary}`}>
                    In-app confirmation (when used)
                  </p>
                </div>
                <p className={`text-[11px] leading-relaxed ${t.textSecondary}`}>
                  A code records a workflow step; it does not independently prove presence or service quality.
                </p>
              </div>

              <div className={`rounded-2xl border p-4 ${t.railBorder} ${t.cardBg} backdrop-blur-md`}>
                <div className="flex items-center gap-2 mb-1.5">
                  <BadgeCheck className="h-4 w-4 text-emerald-400" />
                  <p className={`text-xs font-bold ${t.textPrimary}`}>
                    Payment &amp; settlement
                  </p>
                </div>
                <p className={`text-[11px] leading-relaxed ${t.textSecondary}`}>
                  Payment and settlement status follows the configured provider and recorded finance workflow.
                </p>
              </div>
            </div>
          </div>

          {/* Right Column: Realistic Flagship Smartphone Device Mockup */}
          <div className="lg:col-span-5 flex justify-center items-center relative">
            <SmartphoneDeviceMockup t={t} version={version} />
          </div>
        </div>
      </div>
    </section>
  );
}

export function FaqAndContactSection({
  t,
  openFaq,
  onToggleFaq,
  supportEmail = null,
  supportHelpline = SKAVIA_SUPPORT_PHONE_DISPLAY,
}: {
  t: PublicThemeTokens;
  openFaq: number | null;
  onToggleFaq: (idx: number) => void;
  supportEmail?: string | null;
  supportHelpline?: string;
}) {
  const faqItems = getFaqItems(false);

  return (
    <section id="faq" className={`relative border-b ${t.railBorder} py-20 px-4 sm:px-6 lg:px-8 overflow-hidden scroll-mt-20`}>
      <div className="max-w-7xl mx-auto space-y-12 relative z-10">
        {/* Section Header */}
        <div className="text-center max-w-3xl mx-auto space-y-4">
          <div
            className={`inline-flex items-center gap-2 px-3.5 py-1 rounded-full border text-xs font-mono-code ${
              t.dark
                ? 'border-cyan-400/25 bg-cyan-500/10 text-cyan-300'
                : 'border-sky-300 bg-sky-50 text-sky-700'
            }`}
          >
            <HelpCircle className="h-3.5 w-3.5" />
            <span>TRANSPARENCY &amp; OPERATIONS HUB</span>
          </div>

          <h2 className={`text-3xl sm:text-4xl lg:text-5xl font-extrabold tracking-tight ${t.textPrimary}`}>
            Frequently Asked Questions &amp; Support
          </h2>

          <p className={`text-base sm:text-lg max-w-2xl mx-auto leading-relaxed ${t.textSecondary}`}>
            Answers about service requests, booking confirmations, payment records, and support.
          </p>
        </div>

        <div className="grid grid-cols-1 lg:grid-cols-12 gap-8 lg:gap-12 items-start">
          {/* FAQ Accordion (7 cols) */}
          <div className="lg:col-span-7 space-y-4">
            {faqItems.map((item, idx) => {
              const open = openFaq === idx;
              return (
                <div
                  key={item.q}
                  className={`rounded-2xl border transition-all overflow-hidden ${
                    open
                      ? `${t.cardBg} border-[var(--brand-primary)]/40 dark:border-[#15E7CA]/40 shadow-lg shadow-blue-500/5`
                      : `${t.surfaceBg} ${t.railBorder} hover:border-slate-400/40 dark:hover:border-slate-700/60`
                  }`}
                >
                  <button
                    type="button"
                    onClick={() => onToggleFaq(idx)}
                    className={`w-full px-6 py-5 text-left flex items-center justify-between gap-4 text-sm sm:text-base font-semibold transition-colors ${
                      open ? (t.dark ? 'text-[#15E7CA]' : 'text-[var(--brand-primary)]') : t.textPrimary
                    }`}
                  >
                    <span>{item.q}</span>
                    <div
                      className={`h-7 w-7 rounded-full flex items-center justify-center shrink-0 transition-transform duration-200 ${
                        open ? 'bg-[var(--brand-primary)]/10 dark:bg-[#15E7CA]/15 rotate-180' : 'bg-slate-100 dark:bg-slate-800'
                      }`}
                    >
                      <ChevronDown
                        className={`h-4 w-4 ${open ? (t.dark ? 'text-[#15E7CA]' : 'text-[var(--brand-primary)]') : 'text-slate-500'}`}
                      />
                    </div>
                  </button>
                  {open && (
                    <div className={`px-6 pb-6 text-xs sm:text-sm leading-relaxed border-t ${t.railBorder} pt-4 ${t.textSecondary}`}>
                      {item.a}
                    </div>
                  )}
                </div>
              );
            })}
          </div>

          {/* Support contact card (5 cols) */}
          <div id="contact" className="lg:col-span-5 scroll-mt-20">
            <div className={`rounded-3xl border p-6 sm:p-8 space-y-6 ${t.railBorder} ${t.cardBg} backdrop-blur-md shadow-xl`}>
              <div className="flex items-center justify-between flex-wrap gap-2">
                <div className={`inline-flex items-center gap-2 text-xs font-mono-code uppercase tracking-wider font-semibold ${t.dark ? 'text-[#15E7CA]' : 'text-teal-700'}`}>
                  <Hammer className="h-4 w-4" />
                  <span>SKAVIA support</span>
                </div>
              </div>

              <div className="space-y-2">
                <h3 className={`text-xl sm:text-2xl font-bold ${t.textPrimary}`}>
                  Support and service inquiries
                </h3>
                <p className={`text-xs sm:text-sm leading-relaxed ${t.textSecondary}`}>
                  Call the published support number or submit an inquiry through the website. Response times depend on operating capacity.
                </p>
              </div>

              <div className="space-y-3 pt-2 text-xs">
                {supportEmail && (
                  <div className={`flex items-start gap-3.5 rounded-2xl border p-4 ${t.railBorder} ${t.surfaceBg}`}>
                    <div className="p-2 rounded-xl bg-blue-500/10 text-[#3898EC] shrink-0">
                      <Mail className="h-4 w-4" />
                    </div>
                    <div>
                      <p className={`font-semibold ${t.textPrimary}`}>Support email</p>
                      <a href={`mailto:${supportEmail}`} className="text-slate-500 dark:text-slate-400 font-mono-code text-[11px] mt-0.5 hover:underline">
                        {supportEmail}
                      </a>
                    </div>
                  </div>
                )}

                <div className={`flex items-start gap-3.5 rounded-2xl border p-4 ${t.railBorder} ${t.surfaceBg}`}>
                  <div className="p-2 rounded-xl bg-teal-500/10 text-teal-400 shrink-0">
                    <Phone className="h-4 w-4" />
                  </div>
                  <div>
                    <p className={`font-semibold ${t.textPrimary}`}>
                      Support Escalation Channel
                    </p>
                    <a href={`tel:${SKAVIA_SUPPORT_PHONE_TEL}`} className="text-slate-500 dark:text-slate-400 font-mono-code text-[11px] mt-0.5 hover:underline">
                      {supportHelpline}
                    </a>
                  </div>
                </div>

              </div>

              <div className="pt-2">
                <Link
                  href="/contact"
                  className="w-full inline-flex items-center justify-center gap-2 px-5 py-3 rounded-xl border border-slate-300 dark:border-slate-700 hover:bg-slate-100 dark:hover:bg-slate-800 text-xs font-semibold transition-all text-slate-800 dark:text-slate-200"
                >
                  <Phone className="h-4 w-4 text-[#3898EC]" />
                  <span>Send an online inquiry</span>
                  <ArrowRight className="h-3.5 w-3.5 text-[#3898EC]" />
                </Link>
              </div>
            </div>
          </div>
        </div>
      </div>
    </section>
  );
}
