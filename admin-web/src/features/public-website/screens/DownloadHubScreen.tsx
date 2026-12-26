'use client';

import {
  AlertTriangle,
  ArrowRight,
  Check,
  Copy,
  Download,
  ExternalLink,
  FileText,
  Laptop,
  Smartphone,
  Terminal,
} from 'lucide-react';
import { HomeScreen, Phone_ as Phone, RIBBON } from '../components/brand/AppPreview';
import { HeroAtmosphere } from '../components/HeroAtmosphere';
import { PublicPageShell } from '../components/PublicPageShell';
import { INITIAL_DISTRIBUTION, type DistributionInfo } from '../data/public-site-data';
import { getPlatformDistributionEntry } from '../hooks/use-device-detection';
import { DeviceCompatibilityCard } from '../components/DeviceCompatibilityCard';
import { ProductShowcaseGrid } from '../components/ProductShowcaseGrid';
import { DownloadQrCode } from '../components/DownloadQrCode';
import { useDownloadHub, PLATFORM_TABS, platformTitle } from './use-download-hub';

export function DownloadHubScreen({
  initialDistribution = INITIAL_DISTRIBUTION,
}: {
  initialDistribution?: DistributionInfo;
}) {
  const {
    distribution,
    androidDist,
    detection,
    selectedPlatform,
    setSelectedPlatform,
    userPickedTabRef,
    copiedSha,
    setCopiedSha,
    currentDist,
    androidQrFullUrl,
    isPublished,
    versionLabel,
    buildLabel,
    sizeLabel,
    publishedDateLabel,
    activeInstallerType,
    activeTabMeta,
    handleCopySha,
    handleDownloadClick,
    isAppleUnpublished,
  } = useDownloadHub({ initialDistribution });

  return (
    <PublicPageShell>
      {(t) => (
        <div className="space-y-10 sm:space-y-12 pb-16 sm:pb-24">
          {/* Hero Section */}
          <section className="relative px-4 sm:px-6 lg:px-8 py-16 sm:py-20 overflow-hidden">
            <HeroAtmosphere dark={t.dark} variant="subpage" />

            <div className="max-w-[76rem] mx-auto space-y-4 relative z-10">
              <h1 className="font-heading font-extrabold text-[2.5rem] leading-[1.04] sm:text-6xl lg:text-[4.2rem] tracking-[-0.03em] max-w-4xl text-white">
                Download SKAVIA
                <span className="block mt-1 sm:mt-2 text-white">
                  for {platformTitle(selectedPlatform)}.
                </span>
              </h1>

              <p className="mt-3 text-base sm:text-lg leading-relaxed max-w-2xl text-blue-50">
                Pick your device below. We have already selected the one you seem to be using.
              </p>
            </div>
          </section>

          {/* Interactive Multi-Platform Tab Bar */}
          <section className="px-4 sm:px-6 lg:px-8">
            <div className="max-w-[76rem] mx-auto">
              <div className="flex flex-wrap items-center justify-center gap-2 sm:gap-2.5">
                {PLATFORM_TABS.map((tab) => {
                  const tabDist = getPlatformDistributionEntry(distribution, tab.key);
                  const isTabLive = Boolean(tabDist?.published && tabDist?.downloadUrl);
                  const isDetected =
                    detection.isLoaded && detection.recommendedPlatform === tab.key;
                  const isActive = selectedPlatform === tab.key;
                  const TabIcon =
                    tab.key === 'android' || tab.key === 'ios'
                      ? Smartphone
                      : tab.key === 'linux'
                        ? Terminal
                        : Laptop;

                  return (
                    <button
                      key={tab.key}
                      type="button"
                      onClick={() => {
                        userPickedTabRef.current = true;
                        setSelectedPlatform(tab.key);
                        setCopiedSha(false);
                      }}
                      className={`inline-flex items-center gap-2 rounded-2xl border px-4 py-2.5 text-xs sm:text-sm font-semibold transition-all ${
                        isActive
                          ? 'bg-[var(--brand-primary)] text-[var(--on-brand-primary)] border-transparent shadow-sm scale-[1.02]'
                          : `${t.railBorder} ${t.cardBg} ${t.textPrimary} hover:border-blue-500/40`
                      }`}
                    >
                      <TabIcon className="h-4 w-4 shrink-0" />
                      <span>{tab.label}</span>
                      {isDetected && (
                        <span
                          className={`rounded-full px-2 py-0.5 text-[10px] font-bold ${
                            isActive
                              ? 'bg-white/20 text-white'
                              : 'bg-blue-500/15 text-blue-600 dark:text-sky-300'
                          }`}
                        >
                          Detected
                        </span>
                      )}
                      <span
                        className={`h-2 w-2 rounded-full ${
                          isTabLive
                            ? 'bg-[#0BB5AB]'
                            : tab.key === 'ios' || tab.key === 'macos'
                              ? 'bg-amber-400'
                              : 'bg-slate-400'
                        }`}
                        title={isTabLive ? 'Live Published Release' : 'Pending'}
                      />
                    </button>
                  );
                })}
              </div>
            </div>
          </section>

          {/* Main Action Hub */}
          <section className="px-4 sm:px-6 lg:px-8">
            <div className="max-w-[76rem] mx-auto grid grid-cols-1 lg:grid-cols-12 gap-8 items-start">
              {/* Left Column: Detection + Primary Download Card (7 cols) */}
              <div className="lg:col-span-7 space-y-5">
                <DeviceCompatibilityCard
                  telemetry={detection}
                  distribution={distribution}
                  t={t}
                />

                {/* Selected Platform Release Card */}
                <div
                  className={`rounded-2xl border p-6 sm:p-7 space-y-5 relative overflow-hidden transition-all ${t.railBorder} ${t.cardBg} shadow-sm`}
                >
                  <div className="flex items-center justify-between flex-wrap gap-2 relative z-10">
                    <div className="flex items-center gap-2">
                      <span
                        className={`h-2.5 w-2.5 rounded-full ${
                          isPublished
                            ? 'bg-[#0BB5AB]'
                            : 'bg-amber-500'
                        }`}
                      />
                      <span
                        className={`text-xs font-bold ${
                          isPublished
                            ? 'text-emerald-600 dark:text-emerald-400'
                            : 'text-amber-600 dark:text-amber-400'
                        }`}
                      >
                        {isPublished
                          ? `Ready for ${activeTabMeta.shortLabel}`
                          : `${activeTabMeta.shortLabel} app`}
                      </span>
                    </div>

                    <div className="flex items-center gap-2">
                      {currentDist.arch && (
                        <span className="px-2 py-0.5 rounded-full text-[11px] uppercase bg-slate-500/10 text-slate-600 dark:text-slate-300 border border-slate-500/20">
                          {currentDist.arch}
                        </span>
                      )}
                      <span className="px-2.5 py-0.5 rounded-full text-[11px] font-bold bg-blue-500/10 text-blue-600 dark:text-blue-400 border border-blue-500/20">
                        {isPublished ? `${versionLabel} (${buildLabel})` : 'Coming soon'}
                      </span>
                      <span className="text-xs text-neutral-500 dark:text-neutral-400">
                        {isPublished ? sizeLabel : ''}
                      </span>
                    </div>
                  </div>

                  <div className="relative z-10 space-y-1.5">
                    <h2 className="text-2xl sm:text-3xl font-extrabold text-neutral-950 dark:text-white tracking-tight">
                      SKAVIA {platformTitle(selectedPlatform)}
                    </h2>
                    <p className="text-xs sm:text-sm text-neutral-600 dark:text-neutral-400 leading-relaxed">
                      {currentDist.distributionMethod}
                    </p>
                  </div>

                  {/* Primary Action CTA */}
                  <div className="pt-1 flex flex-col sm:flex-row items-stretch sm:items-center gap-3 relative z-10">
                    {isPublished && currentDist.downloadUrl ? (
                      <a
                        href={currentDist.downloadUrl}
                        download={currentDist.fileName || undefined}
                        target={selectedPlatform === 'ios' ? '_blank' : undefined}
                        rel={selectedPlatform === 'ios' ? 'noopener noreferrer' : undefined}
                        onClick={handleDownloadClick}
                        className="sakuga-spring-tap flex-1 inline-flex items-center justify-center gap-2.5 px-6 py-3.5 rounded-2xl bg-[var(--brand-primary)] text-[var(--on-brand-primary)] hover:brightness-110 text-sm font-bold shadow-sm transition-all text-center active:scale-[0.98]"
                      >
                        {selectedPlatform === 'ios' ? (
                          <ExternalLink className="h-4 w-4 shrink-0" />
                        ) : (
                          <Download className="h-4 w-4 shrink-0" />
                        )}
                        <span>
                          {selectedPlatform === 'android'
                            ? `Download for Android (${sizeLabel})`
                            : selectedPlatform === 'windows'
                              ? activeInstallerType === 'exe' || activeInstallerType === 'msi'
                                ? `Download Windows App Installer (.exe · ${sizeLabel})`
                                : `Download Windows x64 App (${sizeLabel})`
                              : selectedPlatform === 'linux'
                                ? activeInstallerType === 'deb'
                                  ? `Download Linux App (.deb · ${sizeLabel})`
                                  : `Download Linux x64 App (.tar.gz · ${sizeLabel})`
                                : selectedPlatform === 'macos'
                                  ? `Download macOS App (${sizeLabel})`
                                  : 'Open App Store / TestFlight'}
                        </span>
                        <ArrowRight className="h-4 w-4 shrink-0" />
                      </a>
                    ) : isAppleUnpublished ? (
                      <div className="flex-1 rounded-2xl border border-amber-500/30 bg-amber-500/10 p-4 text-xs text-amber-800 dark:text-amber-200 flex items-start gap-2.5">
                        <AlertTriangle className="h-4 w-4 shrink-0 mt-0.5" />
                        <div className="space-y-1">
                          <p className="font-bold">
                            Not available yet
                          </p>
                          <p className="leading-relaxed opacity-90">
                            {selectedPlatform === 'ios'
                              ? 'The iPhone and iPad app is not on the App Store yet.'
                              : 'The Mac app is not available to download yet.'}
                          </p>
                        </div>
                      </div>
                    ) : (
                      <div className="flex-1 rounded-2xl border border-amber-500/30 bg-amber-500/10 px-5 py-3 text-xs font-semibold text-amber-700 dark:text-amber-300">
                        The {activeTabMeta.shortLabel} app is not available to download yet.
                      </div>
                    )}

                    {isPublished && currentDist.sha256Checksum && (
                      <button
                        type="button"
                        onClick={() => handleCopySha(currentDist.sha256Checksum ?? '')}
                        className="inline-flex items-center justify-center gap-1.5 px-4 py-3.5 rounded-2xl border border-neutral-300 dark:border-[var(--border-subtle)] hover:bg-neutral-100 dark:hover:bg-neutral-800 text-xs transition text-neutral-700 dark:text-neutral-300 active:scale-[0.98]"
                        title="Copy SHA-256 Checksum"
                      >
                        {copiedSha ? (
                          <Check className="h-4 w-4 text-emerald-500" />
                        ) : (
                          <Copy className="h-4 w-4" />
                        )}
                        <span>{copiedSha ? 'SHA-256 Copied' : 'Copy Checksum'}</span>
                      </button>
                    )}
                  </div>

                  {/* Cryptographic SHA-256 Checksum Block */}
                  {isPublished && currentDist.sha256Checksum && (
                    <div className="pt-1 relative z-10 space-y-1.5">
                      <div className="flex items-center justify-between text-xs text-neutral-500">
                        <span className="font-medium text-[11px] font-semibold">
                          Package SHA-256 Checksum ({currentDist.fileName || 'verified'})
                        </span>
                        <span className="text-[10px]">
                          Verify file integrity before launching
                        </span>
                      </div>
                      <div className="p-2.5 rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-surface-subtle)]/60 overflow-x-auto">
                        <code className="text-[11px] text-emerald-600 dark:text-teal-400 break-all select-all">
                          {currentDist.sha256Checksum}
                        </code>
                      </div>
                    </div>
                  )}
                </div>

                {/* Live Admin Release Notes Card */}
                {currentDist.releaseNotes && (
                  <div className={`p-5 sm:p-6 rounded-2xl border ${t.railBorder} ${t.cardBg} space-y-3`}>
                    <div className="flex items-center justify-between flex-wrap gap-2">
                      <div className="flex items-center gap-2">
                        <FileText className="h-4 w-4 text-[#3898EC]" />
                        <span className="text-xs font-bold text-neutral-900 dark:text-white">
                          What&apos;s New in {versionLabel}
                        </span>
                      </div>
                      <span className="text-[11px] text-neutral-400">
                        Released {publishedDateLabel}
                      </span>
                    </div>
                    <div className="p-3.5 rounded-xl border border-[var(--border-subtle)]/70 bg-[var(--bg-surface-subtle)]/40 text-xs sm:text-sm text-neutral-700 dark:text-neutral-300 whitespace-pre-wrap leading-relaxed font-sans">
                      {currentDist.releaseNotes}
                    </div>
                  </div>
                )}
              </div>

              {/* Right Column: Android Mobile QR Transfer + Phone Preview (5 cols) */}
              <div className="lg:col-span-5 space-y-4">
                {androidDist?.published && androidQrFullUrl ? (
                  <DownloadQrCode url={androidQrFullUrl} variant="horizontal" />
                ) : (
                  <div className={`rounded-2xl border p-5 text-sm ${t.railBorder} ${t.cardBg} ${t.textSecondary}`}>
                    A QR code will appear here when the Android app is available.
                  </div>
                )}
                <div
                  aria-hidden="true"
                  className="relative hidden h-[27rem] overflow-hidden rounded-[2rem] lg:block"
                  style={{ background: RIBBON[1] }}
                >
                  <div className="absolute left-1/2 top-10 -translate-x-1/2">
                    <Phone>
                      <HomeScreen />
                    </Phone>
                  </div>
                </div>
              </div>
            </div>
          </section>

          {/* Visual Multi-Product & Platform Showcase Grid */}
          <section className="px-4 sm:px-6 lg:px-8">
            <div className="max-w-[76rem] mx-auto">
              <ProductShowcaseGrid
                distribution={distribution}
                t={t}
                selectedPlatform={selectedPlatform}
                onSelectPlatform={(platform) => {
                  userPickedTabRef.current = true;
                  setSelectedPlatform(platform);
                  setCopiedSha(false);
                }}
              />
            </div>
          </section>

          {/* Dynamic 4-Step Installation Guide matching active platform tab */}
          <section className="px-4 sm:px-6 lg:px-8">
            <div className="max-w-[76rem] mx-auto space-y-8">
              <div className="text-center max-w-2xl mx-auto space-y-2">
                <span className="text-xs font-medium text-[var(--brand-primary)] font-semibold">
                  {activeTabMeta.shortLabel} Setup Guide
                </span>
                <h2 className="text-2xl sm:text-3xl font-extrabold text-neutral-900 dark:text-white tracking-tight">
                  How to Install SKAVIA on {activeTabMeta.shortLabel}
                </h2>
                <p className="text-xs sm:text-sm text-neutral-500 dark:text-neutral-400">
                  It takes a few minutes.
                </p>
              </div>

              <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
                {activeTabMeta.installSteps.map((item) => (
                  <div
                    key={item.step}
                    className={`p-6 rounded-2xl border ${t.railBorder} ${t.cardBg} space-y-3 relative overflow-hidden`}
                  >
                    <span className="text-3xl font-extrabold text-neutral-200 dark:text-neutral-800">
                      {item.step}
                    </span>
                    <h3 className="text-sm font-bold text-neutral-900 dark:text-white">
                      {item.title}
                    </h3>
                    <p className="text-xs text-neutral-500 dark:text-neutral-400 leading-relaxed">
                      {item.desc}
                    </p>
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
