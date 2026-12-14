'use client';

import { useEffect, useRef, useState } from 'react';
import Link from 'next/link';
import {
  ArrowRight,
  BadgeCheck,
  Check,
  ChevronDown,
  Copy,
  AlertTriangle,
  Download,
  ExternalLink,
  Hammer,
  Laptop,
  HelpCircle,
  KeyRound,
  Mail,
  MapPin,
  Phone,
  ShieldCheck,
  Smartphone,
  Terminal,
} from 'lucide-react';
import { useSakugaToast } from '@/components/sakuga';
import { formatBytes } from '@/lib/formatters';
import { SKAVIA_SUPPORT_PHONE_DISPLAY, SKAVIA_SUPPORT_PHONE_TEL } from '@/lib/public-contact';
import { SmartphoneDeviceMockup } from './SmartphoneDeviceMockup';
import { DeviceCompatibilityCard } from './DeviceCompatibilityCard';
import { ProductShowcaseGrid } from './ProductShowcaseGrid';
import { HeroAtmosphere } from './HeroAtmosphere';
import type { AppReleasePlatform } from '@/lib/contracts';
import { getPlatformDistributionEntry, useDeviceDetection } from '../hooks/use-device-detection';
import {
  getFaqItems,
  getMobileFeatures,
  getWorkerOnboardingSteps,
  type DistributionInfo,
  type PublicThemeTokens,
} from '../data/public-site-data';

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

const HOME_PLATFORM_OPTIONS: Array<{
  key: AppReleasePlatform;
  label: string;
}> = [
  { key: 'android', label: 'Android APK' },
  { key: 'windows', label: 'Windows x64' },
  { key: 'linux', label: 'Linux x64' },
  { key: 'macos', label: 'macOS' },
  { key: 'ios', label: 'iPhone / iPad' },
];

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

  const telemetry = useDeviceDetection(distribution.android.minSdkVersion ?? 24);
  const [selectedPlatform, setSelectedPlatform] = useState<AppReleasePlatform>('android');
  const userPickedRef = useRef(false);

  useEffect(() => {
    if (telemetry.isLoaded && !userPickedRef.current) {
      setSelectedPlatform(telemetry.recommendedPlatform);
    }
  }, [telemetry.isLoaded, telemetry.recommendedPlatform]);

  const activeEntry = getPlatformDistributionEntry(distribution, selectedPlatform);
  const isPublished = Boolean(activeEntry?.published && activeEntry?.downloadUrl);
  const downloadUrl = activeEntry?.downloadUrl || '';
  const sha256 = activeEntry?.sha256Checksum || '';
  const version = activeEntry?.version ?? 'Pending';

  const publishedDateLabel = activeEntry?.publishedAt
    ? new Intl.DateTimeFormat('en-GB', { dateStyle: 'medium', timeZone: 'UTC' }).format(
        new Date(activeEntry.publishedAt)
      )
    : 'Pending Publication';

  const sizeLabel =
    activeEntry?.fileSizeBytes && activeEntry.fileSizeBytes > 0
      ? formatBytes(activeEntry.fileSizeBytes, 1)
      : 'Not published';

  const handleCopySha = async () => {
    if (!sha256) return;
    try {
      await navigator.clipboard.writeText(sha256);
      setCopiedSha(true);
      showToast('SHA-256 checksum copied to clipboard', 'success');
      setTimeout(() => setCopiedSha(false), 2500);
    } catch {
      showToast('Unable to copy to clipboard', 'info');
    }
  };

  const installerExt = (activeEntry?.installerType || '').toLowerCase();
  const buttonText =
    selectedPlatform === 'android'
      ? `Download Android APK (${sizeLabel})`
      : selectedPlatform === 'windows'
        ? installerExt === 'exe' || installerExt === 'msi'
          ? `Download Windows App Installer (.exe · ${sizeLabel})`
          : `Download Windows x64 App (${sizeLabel})`
        : selectedPlatform === 'linux'
          ? installerExt === 'deb'
            ? `Download Linux App (.deb · ${sizeLabel})`
            : `Download Linux x64 App (.tar.gz · ${sizeLabel})`
          : selectedPlatform === 'macos'
            ? `Download macOS App (${sizeLabel})`
            : 'Open App Store / TestFlight';

  const isAppleGate = (selectedPlatform === 'ios' || selectedPlatform === 'macos') && !isPublished;

  return (
    <section id="download" className={`relative border-b ${t.railBorder} py-20 px-4 sm:px-6 lg:px-8 overflow-hidden scroll-mt-20`}>
      <HeroAtmosphere dark={t.dark} variant="subpage" />

      {/* Centered Modern Header */}
      <div className="max-w-3xl mx-auto text-center mb-10 relative z-10 space-y-4">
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
          <span>MULTI-PLATFORM RELEASE HUB · ANDROID · WINDOWS · LINUX</span>
        </div>
        <h2 className={`text-3xl sm:text-4xl lg:text-5xl font-extrabold tracking-tight ${t.textPrimary}`}>
          Download SKAVIA for Your Device
        </h2>
        <p className={`text-base sm:text-lg max-w-2xl mx-auto leading-relaxed ${t.textSecondary}`}>
          Your browser and OS are detected automatically to recommend the right verified package across Android, Windows Desktop, Linux Desktop, and Apple release status.
        </p>

        {/* Interactive Platform Tabs right on Homepage */}
        <div className="pt-2 flex flex-wrap items-center justify-center gap-2">
          {HOME_PLATFORM_OPTIONS.map((opt) => {
            const entry = getPlatformDistributionEntry(distribution, opt.key);
            const live = Boolean(entry?.published && entry?.downloadUrl);
            const isDetected = telemetry.isLoaded && telemetry.recommendedPlatform === opt.key;
            const active = selectedPlatform === opt.key;
            const Icon =
              opt.key === 'android' || opt.key === 'ios'
                ? Smartphone
                : opt.key === 'linux'
                  ? Terminal
                  : Laptop;
            return (
              <button
                key={opt.key}
                type="button"
                onClick={() => {
                  userPickedRef.current = true;
                  setSelectedPlatform(opt.key);
                  setCopiedSha(false);
                }}
                className={`inline-flex items-center gap-1.5 rounded-xl border px-3.5 py-2 text-xs font-semibold transition-all ${
                  active
                    ? 'bg-[var(--brand-primary)] text-[var(--on-brand-primary)] border-transparent shadow-md'
                    : `${t.railBorder} ${t.cardBg} ${t.textPrimary} hover:border-blue-500/40`
                }`}
              >
                <Icon className="h-3.5 w-3.5 shrink-0" />
                <span>{opt.label}</span>
                {isDetected && (
                  <span
                    className={`rounded-full px-1.5 py-0.5 text-[9px] font-bold uppercase ${
                      active ? 'bg-white/20 text-white' : 'bg-blue-500/15 text-blue-600 dark:text-sky-300'
                    }`}
                  >
                    Detected
                  </span>
                )}
                <span
                  className={`h-1.5 w-1.5 rounded-full ${
                    live ? 'bg-emerald-400' : opt.key === 'ios' || opt.key === 'macos' ? 'bg-amber-400' : 'bg-slate-400'
                  }`}
                />
              </button>
            );
          })}
        </div>
      </div>

      <div className="max-w-7xl mx-auto relative z-10">
        <div className="mb-12">
          <ProductShowcaseGrid
            distribution={distribution}
            t={t}
            selectedPlatform={selectedPlatform}
            onSelectPlatform={(platform) => {
              userPickedRef.current = true;
              setSelectedPlatform(platform);
              setCopiedSha(false);
            }}
          />
        </div>

        <div className="grid grid-cols-1 lg:grid-cols-12 gap-8 lg:gap-12 items-center">
          {/* Left Column: Auto Detection + Direct Download + Verification */}
          <div className="lg:col-span-7 space-y-6">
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
                      isPublished
                        ? t.dark
                          ? 'bg-emerald-500/15 text-emerald-400 border border-emerald-500/30'
                          : 'bg-emerald-50 text-emerald-700 border border-emerald-300'
                        : 'bg-amber-500/10 text-amber-700 dark:text-amber-300 border border-amber-500/30'
                    }`}
                  >
                    {isPublished ? `v${version}` : 'Apple Signing Gated'}
                  </span>
                  <span suppressHydrationWarning className={`text-xs ${t.textMuted}`}>
                    {publishedDateLabel}
                  </span>
                </div>
                <span className="text-xs font-mono-code px-2.5 py-0.5 rounded-full border border-blue-500/20 bg-blue-500/5 text-[#3898EC]">
                  {activeEntry?.arch ? `${activeEntry.arch.toUpperCase()} · ` : ''}
                  {sizeLabel}
                </span>
              </div>

              <p className={`text-sm leading-relaxed ${t.textSecondary}`}>
                {activeEntry?.distributionMethod ||
                  'Verified release package managed directly from SKAVIA Super Admin Release Control.'}
              </p>

              {/* Primary Download Button + Dedicated Full Hub Link */}
              <div className="flex flex-col sm:flex-row items-stretch sm:items-center gap-3">
                <div className="relative flex-1">
                  {isPublished && downloadUrl ? (
                    <a
                      href={downloadUrl}
                      download={activeEntry?.fileName || undefined}
                      target={selectedPlatform === 'ios' ? '_blank' : undefined}
                      rel={selectedPlatform === 'ios' ? 'noopener noreferrer' : undefined}
                      className="w-full inline-flex items-center justify-center gap-2.5 px-6 py-4 rounded-2xl bg-gradient-to-r from-[#003399] to-[#1D4ED8] hover:from-[#002266] hover:to-[#1e40af] text-white font-semibold text-sm shadow-xl shadow-blue-900/30 transition-all text-center hover:scale-[1.01]"
                    >
                      {selectedPlatform === 'ios' ? (
                        <ExternalLink className="h-4 w-4 shrink-0" />
                      ) : (
                        <Download className="h-4 w-4 shrink-0" />
                      )}
                      <span>{buttonText}</span>
                    </a>
                  ) : isAppleGate ? (
                    <div className="rounded-2xl border border-amber-500/30 bg-amber-500/10 p-4 text-xs text-amber-800 dark:text-amber-200 flex items-start gap-2">
                      <AlertTriangle className="h-4 w-4 shrink-0 mt-0.5" />
                      <span>
                        Apple iOS &amp; macOS builds pass CI validation and await owner Apple Developer Program certificates before TestFlight / App Store / notarized DMG distribution.
                      </span>
                    </div>
                  ) : (
                    <p className={`rounded-2xl border p-4 text-sm ${t.railBorder} ${t.textSecondary}`}>
                      Release pending Super Admin publication.
                    </p>
                  )}
                </div>

                <Link
                  href="/download"
                  className={`inline-flex items-center justify-center gap-2 px-5 py-4 rounded-2xl border ${t.railBorder} ${t.surfaceBg} ${t.textPrimary} text-xs font-semibold hover:border-blue-500/50 transition shrink-0`}
                >
                  <span>QR &amp; Install Guide</span>
                  <ArrowRight className="h-3.5 w-3.5" />
                </Link>
              </div>

              {/* Security Trust Badges */}
              <div className="flex items-center gap-4 text-xs pt-1 flex-wrap">
                <div className="flex items-center gap-1.5 text-emerald-500">
                  <ShieldCheck className="h-4 w-4" />
                  <span className="font-semibold">
                    {sha256 ? 'SHA-256 verified binary' : 'Awaiting published checksum'}
                  </span>
                </div>
                <span className={t.textMuted}>&bull;</span>
                <span className={t.textMuted}>
                  {selectedPlatform === 'android' && activeEntry?.minSdkVersion
                    ? `Minimum Android API ${activeEntry.minSdkVersion} (Android 7.0+)`
                    : selectedPlatform === 'windows'
                      ? 'Windows 10 / 11 (x64 & ARM64 emulation)'
                      : selectedPlatform === 'linux'
                        ? 'Linux x64 (GTK 3 runtime)'
                        : 'Super Admin controlled release status'}
                </span>
              </div>

              {/* SHA-256 Checksum & Notes Accordions */}
              {sha256 && (
                <div className={`pt-4 border-t ${t.railBorder} space-y-3`}>
                  <div className="flex items-center justify-between">
                    <button
                      type="button"
                      onClick={() => setShaExpanded(!shaExpanded)}
                      className={`flex items-center gap-1.5 text-xs font-mono-code ${t.textSecondary} hover:${t.textPrimary}`}
                    >
                      <span>Package file SHA-256 ({activeEntry?.fileName || 'verified'})</span>
                      <ChevronDown
                        className={`h-3.5 w-3.5 transition-transform ${shaExpanded ? 'rotate-180' : ''}`}
                      />
                    </button>

                    <button
                      type="button"
                      onClick={handleCopySha}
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

                  {shaExpanded && (
                    <div className={`p-3 rounded-lg border font-mono-code text-[11px] break-all select-all ${t.railBorder} ${t.surfaceBg} text-[#15E7CA]`}>
                      {sha256}
                    </div>
                  )}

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
                        {activeEntry?.releaseNotes ??
                          `SKAVIA ${selectedPlatform.toUpperCase()} release v${version} (${sizeLabel}).`}
                      </p>
                    )}
                  </div>
                </div>
              )}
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
            <SmartphoneDeviceMockup t={t} version={distribution.android.version ?? version} />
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
