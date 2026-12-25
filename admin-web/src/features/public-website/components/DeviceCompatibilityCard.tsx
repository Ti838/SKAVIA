'use client';

import {
  AlertTriangle,
  CheckCircle2,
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
  if (!telemetry.isLoaded) {
    return (
      <div
        suppressHydrationWarning
        className={`p-4 rounded-xl border ${t.railBorder} ${t.subtleCardBg}`}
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
    deviceCategory,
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
            </div>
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
        <p className="font-semibold pt-0.5">{recommendation.actionHint}</p>
      </div>

    </div>
  );
}
