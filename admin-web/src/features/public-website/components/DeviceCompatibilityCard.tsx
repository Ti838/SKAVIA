'use client';

import { useState } from 'react';
import {
  AlertTriangle,
  CheckCircle2,
  ChevronDown,
  Cpu,
  Info,
  Monitor,
  Smartphone,
  Tablet,
} from 'lucide-react';
import {
  evaluatePlatformRecommendation,
  type DeviceTelemetry,
} from '../hooks/use-device-detection';
import type { DistributionInfo, PublicThemeTokens } from '../data/public-site-data';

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
    architecture,
    browser,
    browserVersion,
    deviceCategory,
    screen,
    hardware,
    network,
    pwaFeatures,
  } = telemetry;

  const recommendation = evaluatePlatformRecommendation({
    telemetry,
    distribution,
  });

  const CategoryIcon =
    deviceCategory === 'Mobile'
      ? Smartphone
      : deviceCategory === 'Tablet'
        ? Tablet
        : Monitor;

  const networkLabel =
    network.effectiveType === '4g'
      ? '4G / Broadband'
      : network.effectiveType === 'Unknown'
        ? 'Online'
        : network.effectiveType.toUpperCase();

  const StatusIcon =
    recommendation.verdictTone === 'ready'
      ? CheckCircle2
      : recommendation.verdictTone === 'warning'
        ? AlertTriangle
        : Info;

  const statusColorClass =
    recommendation.verdictTone === 'ready'
      ? 'bg-emerald-500/10 border-emerald-500/30 text-emerald-700 dark:text-emerald-200'
      : recommendation.verdictTone === 'warning'
        ? 'bg-amber-500/10 border-amber-500/30 text-amber-800 dark:text-amber-200'
        : 'bg-sky-500/10 border-sky-500/30 text-sky-700 dark:text-sky-200';

  return (
    <div
      suppressHydrationWarning
      className={`rounded-2xl border p-5 sm:p-6 ${t.railBorder} ${t.cardBg} backdrop-blur-md shadow-md space-y-4`}
    >
      {/* Top Banner: Detected Device Summary & System Recommendation */}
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
              {architecture !== 'unknown' && (
                <span className="inline-flex items-center gap-1 text-[11px] font-mono-code px-2 py-0.5 rounded-full border border-blue-500/30 bg-blue-500/10 text-blue-700 dark:text-sky-300 font-semibold uppercase">
                  <Cpu className="h-3 w-3" />
                  {architecture}
                </span>
              )}
              <span
                className={`text-[11px] font-mono-code px-2 py-0.5 rounded-full border ${
                  t.dark
                    ? 'border-slate-700 bg-slate-800/60 text-slate-300'
                    : 'border-slate-300 bg-slate-100 text-slate-700'
                }`}
              >
                {browser} {browserVersion.split('.')[0] ? `v${browserVersion.split('.')[0]}` : ''}
              </span>
            </div>
            <p className={`text-xs ${t.textSecondary} mt-0.5`}>
              Auto-Detected: {deviceCategory} · Network: {network.online ? networkLabel : 'Offline'}
            </p>
          </div>
        </div>

        {/* Status Badge */}
        <div>
          <span
            className={`inline-flex items-center gap-1.5 px-3 py-1 rounded-full border text-xs font-semibold ${statusColorClass}`}
          >
            <StatusIcon className="h-3.5 w-3.5 shrink-0" />
            <span>{recommendation.badgeLabel}</span>
          </span>
        </div>
      </div>

      {/* Clear Human-Friendly Recommendation Explanation */}
      <div className={`p-4 rounded-xl border text-xs leading-relaxed space-y-1.5 ${statusColorClass}`}>
        <p className="font-bold text-sm">{recommendation.headline}</p>
        <p className="opacity-95">{recommendation.explanation}</p>
        <p className="font-semibold pt-0.5">Recommended next step: {recommendation.actionHint}</p>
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
            <span>Browser-Reported Hardware, Architecture &amp; Network Telemetry</span>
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
              <p className={t.textMuted}>CPU &amp; Arch</p>
              <p className={`font-semibold ${t.textPrimary} mt-0.5 uppercase`}>
                {architecture !== 'unknown' ? architecture : 'Generic'} ·{' '}
                {hardware.cpuCores ? `${hardware.cpuCores} Cores` : 'Restricted'}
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
                  : 'Privacy Restricted'}
              </p>
              <p className={`text-[10px] ${t.textSecondary}`}>
                Client RAM Estimate
              </p>
            </div>

            <div>
              <p className={t.textMuted}>Web Standards</p>
              <p className={`font-semibold ${t.textPrimary} mt-0.5`}>
                {pwaFeatures.webAuthn ? 'WebAuthn + ' : ''}
                {pwaFeatures.serviceWorker ? 'SW Ready' : 'Standard'}
              </p>
              <p className={`text-[10px] ${t.textSecondary}`}>
                Touch points: {hardware.maxTouchPoints}
              </p>
            </div>
          </div>
        )}
      </div>
    </div>
  );
}
