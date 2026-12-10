'use client';

import { useState } from 'react';
import Link from 'next/link';
import {
  AlertTriangle,
  CheckCircle2,
  ChevronDown,
  ExternalLink,
  Info,
  Monitor,
  ShieldAlert,
  Smartphone,
  Tablet,
} from 'lucide-react';
import type { DeviceTelemetry } from '../hooks/use-device-detection';
import type { DistributionInfo, PublicThemeTokens } from '../public-site-data';

interface DeviceCompatibilityCardProps {
  telemetry: DeviceTelemetry;
  distribution?: DistributionInfo;
  t: PublicThemeTokens;
}

export function DeviceCompatibilityCard({
  telemetry,
  distribution,
  t,
}: DeviceCompatibilityCardProps) {
  const [detailsOpen, setDetailsOpen] = useState(false);

  if (!telemetry.isLoaded) {
    return (
      <div
        suppressHydrationWarning
        className={`p-4 rounded-xl border animate-pulse ${t.railBorder} ${t.subtleCardBg}`}
      >
        <div className="flex items-center gap-2">
          <div className="h-4 w-4 rounded-full bg-blue-500/30" />
          <div className="h-3 w-48 rounded bg-slate-400/20" />
        </div>
      </div>
    );
  }

  const {
    os,
    osVersion,
    browser,
    browserVersion,
    deviceCategory,
    screen,
    hardware,
    network,
    pwaFeatures,
    compatibilityStatus,
    isAndroid,
    isIOS,
    isAndroidVersionSupported,
  } = telemetry;

  // Icon for category
  const CategoryIcon =
    deviceCategory === 'Mobile'
      ? Smartphone
      : deviceCategory === 'Tablet'
      ? Tablet
      : Monitor;

  const networkLabel =
    network.effectiveType === '4g'
      ? '4G (browser-reported)'
      : network.effectiveType === 'Unknown'
      ? 'Not reported'
      : network.effectiveType.toUpperCase();
  const minSdkVersion = distribution?.android.minSdkVersion ?? null;
  const compatibilityLabel = {
    android_version_supported: 'Reported Android version meets minimum',
    android_version_below_minimum: 'Reported Android version is below minimum',
    android_version_unknown: 'Android version not reported',
    incompatible_ios: 'iOS device · APK is Android only',
    desktop_transfer: 'Desktop browser',
    device_unknown: 'Device details unavailable',
  }[compatibilityStatus];
  const StatusIcon = compatibilityStatus === 'android_version_below_minimum' || compatibilityStatus === 'incompatible_ios'
    ? AlertTriangle
    : compatibilityStatus === 'android_version_supported'
      ? CheckCircle2
      : Info;
  const statusColorClass = compatibilityStatus === 'android_version_supported'
    ? 'bg-emerald-500/10 border-emerald-500/20 text-emerald-700 dark:text-emerald-200'
    : compatibilityStatus === 'android_version_below_minimum' || compatibilityStatus === 'incompatible_ios'
      ? 'bg-amber-500/10 border-amber-500/20 text-amber-800 dark:text-amber-200'
      : 'bg-slate-500/10 border-slate-500/20 text-slate-700 dark:text-slate-200';

  return (
    <div
      suppressHydrationWarning
      className={`rounded-2xl border p-5 sm:p-6 ${t.railBorder} ${t.cardBg} backdrop-blur-md shadow-md space-y-4`}
    >
      {/* Top Banner: Detected Device Summary & Real-Time Pill */}
      <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-3">
        <div className="flex items-center gap-2.5">
          <div
            className={`p-2 rounded-xl ${
              t.dark ? 'bg-blue-500/10 text-cyan-400' : 'bg-blue-50 text-[var(--brand-primary)]'
            }`}
          >
            <CategoryIcon className="h-5 w-5" />
          </div>
          <div>
            <div className="flex items-center gap-2 flex-wrap">
              <span className={`text-sm font-bold ${t.textPrimary}`}>
                {os} {osVersion ? `v${osVersion}` : ''}
              </span>
              <span
                className={`text-[11px] font-mono-code px-2 py-0.5 rounded-full border ${
                  t.dark
                    ? 'border-slate-700 bg-slate-800/60 text-slate-300'
                    : 'border-slate-300 bg-slate-100 text-slate-700'
                }`}
              >
                {browser} {browserVersion.split('.')[0] ? `v${browserVersion.split('.')[0]}` : ''}
              </span>
              <span className="text-[10px] font-semibold px-2 py-0.5 rounded-full bg-slate-500/10 text-slate-600 dark:text-slate-300 border border-slate-500/20">
                {isAndroid ? 'Android APK' : isIOS ? 'iOS device' : 'Device details'}
              </span>
            </div>
            <p className={`text-xs ${t.textSecondary} mt-0.5`}>
              Browser reports: {deviceCategory} · Network: {network.online ? networkLabel : 'Offline'}
            </p>
          </div>
        </div>

        {/* Status Badge */}
        <div>
          <span className={`inline-flex items-center gap-1.5 px-3 py-1 rounded-full border text-xs font-semibold ${statusColorClass}`}>
            <StatusIcon className="h-3.5 w-3.5" />
            <span>{compatibilityLabel}</span>
          </span>
        </div>
      </div>

      {/* Dynamic Recommendation Message */}
      <div
        className={`p-3.5 rounded-xl border text-xs leading-relaxed ${
          compatibilityStatus === 'incompatible_ios'
            ? t.dark
              ? 'bg-amber-500/10 border-amber-500/20 text-amber-200'
              : 'bg-amber-50 border-amber-200 text-amber-800'
            : compatibilityStatus === 'desktop_transfer'
            ? t.dark
              ? 'bg-blue-500/10 border-blue-500/20 text-cyan-200'
              : 'bg-sky-50 border-sky-200 text-sky-800'
            : t.dark
            ? 'bg-emerald-500/10 border-emerald-500/20 text-emerald-200'
            : 'bg-emerald-50 border-emerald-200 text-emerald-800'
        }`}
      >
        {(compatibilityStatus === 'android_version_supported' || compatibilityStatus === 'android_version_below_minimum' || compatibilityStatus === 'android_version_unknown') && (
          <p>
            {isAndroidVersionSupported === true && minSdkVersion !== null
              ? `Browser reports Android ${osVersion ?? ''}; this meets the listed minimum API ${minSdkVersion}. Android still checks the APK and device when installing.`
              : isAndroidVersionSupported === false && minSdkVersion !== null
                ? `Browser reports Android ${osVersion ?? ''}; this may be below the release minimum API ${minSdkVersion}. Check the device settings before downloading.`
                : `Browser reports an Android device but did not provide enough information to check minimum API ${minSdkVersion ?? 'because no minimum is listed for this release'}.`}
          </p>
        )}

        {compatibilityStatus === 'incompatible_ios' && (
          <div className="space-y-1.5">
            <p>
              Android APKs cannot be installed on iPhone or iPad. {distribution?.ios.published
                ? 'Use the published App Store link.'
                : 'No App Store release link is currently listed.'}
            </p>
            <div className="pt-1">
              {distribution?.ios.published && distribution.ios.storeUrl ? (
                <a href={distribution.ios.storeUrl} className="inline-flex items-center gap-1 font-semibold underline hover:opacity-80">
                  <span>Open App Store listing</span>
                  <ExternalLink className="h-3 w-3" />
                </a>
              ) : (
                <Link href="/customer-portal" className="inline-flex items-center gap-1 font-semibold underline hover:opacity-80">
                  <span>Open SKAVIA web portal</span>
                  <ExternalLink className="h-3 w-3" />
                </Link>
              )}
            </div>
          </div>
        )}

        {compatibilityStatus === 'desktop_transfer' && (
          <p>
            <strong>Desktop browser detected:</strong> Download an Android APK here and transfer it to a compatible Android device if needed. The Android installer confirms package compatibility.
          </p>
        )}
        {compatibilityStatus === 'device_unknown' && (
          <p>The browser did not expose enough information to check this device. Review the listed Android minimum and package details.</p>
        )}
      </div>

      {/* Accordion: Detailed Hardware & Network Telemetry */}
      <div className="border-t pt-3">
        <button
          type="button"
          onClick={() => setDetailsOpen(!detailsOpen)}
          className={`w-full flex items-center justify-between text-xs font-mono-code ${t.textSecondary} hover:${t.textPrimary} transition-colors`}
        >
          <div className="flex items-center gap-1.5">
            <Info className="h-3.5 w-3.5 text-blue-500" />
            <span>Browser-Reported Hardware & Network Telemetry</span>
          </div>
          <ChevronDown
            className={`h-3.5 w-3.5 transition-transform ${
              detailsOpen ? 'rotate-180' : ''
            }`}
          />
        </button>

        {detailsOpen && (
          <div
            className={`mt-3 p-3.5 rounded-xl border grid grid-cols-2 sm:grid-cols-4 gap-3 text-xs font-mono-code ${t.railBorder} ${t.surfaceBg}`}
          >
            <div>
              <p className={t.textMuted}>Screen &amp; DPR</p>
              <p className={`font-semibold ${t.textPrimary} mt-0.5`}>
                {screen.width} × {screen.height}
              </p>
              <p className={`text-[10px] ${t.textSecondary}`}>
                {screen.dpr}x Device Pixel Ratio
              </p>
            </div>

            <div>
              <p className={t.textMuted}>CPU Cores</p>
              <p className={`font-semibold ${t.textPrimary} mt-0.5`}>
                {hardware.cpuCores ? `${hardware.cpuCores} Logical Cores` : 'Restricted'}
              </p>
              <p className={`text-[10px] ${t.textSecondary}`}>
                Hardware Concurrency
              </p>
            </div>

            <div>
              <p className={t.textMuted}>Device Memory</p>
              <p className={`font-semibold ${t.textPrimary} mt-0.5`}>
                {hardware.deviceMemoryGb
                  ? `${hardware.deviceMemoryGb} GB (Approx)`
                  : 'Safari/Firefox Privacy'}
              </p>
              <p className={`text-[10px] ${t.textSecondary}`}>
                Client RAM Estimate
              </p>
            </div>

            <div>
              <p className={t.textMuted}>Network Speed</p>
              <p className={`font-semibold ${t.textPrimary} mt-0.5`}>
                {networkLabel}
                {network.downlinkMbps ? ` · ${network.downlinkMbps} Mbps` : ''}
              </p>
              <p className={`text-[10px] ${t.textSecondary}`}>
                {network.rttMs ? `${network.rttMs}ms RTT` : 'Not reported'}
              </p>
            </div>

            <div className="col-span-2 sm:col-span-4 border-t pt-2 mt-1 flex flex-wrap items-center gap-x-4 gap-y-1 text-[11px]">
              <span className={t.textMuted}>Web Capabilities:</span>
              <span
                className={
                  pwaFeatures.serviceWorker ? 'text-emerald-500' : 'text-slate-400'
                }
              >
                ServiceWorker: {pwaFeatures.serviceWorker ? 'Active' : 'No'}
              </span>
              <span
                className={
                  pwaFeatures.webAuthn ? 'text-emerald-500' : 'text-slate-400'
                }
              >
                Passkeys (WebAuthn): {pwaFeatures.webAuthn ? 'Supported' : 'No'}
              </span>
              <span
                className={
                  pwaFeatures.storageEstimate
                    ? 'text-emerald-500'
                    : 'text-slate-400'
                }
              >
                Storage API: {pwaFeatures.storageEstimate ? 'Available' : 'No'}
              </span>
            </div>
          </div>
        )}
      </div>

      {/* Transparent Disclaimer */}
      <div className="flex items-start gap-2 pt-1 text-[11px] leading-relaxed text-slate-500">
        <ShieldAlert className="h-3.5 w-3.5 shrink-0 mt-0.5 text-slate-400" />
        <p>
          This checks browser-reported device details only. It cannot confirm the APK&apos;s ABI or guarantee installation; Android checks the actual package on the device.
        </p>
      </div>
    </div>
  );
}
