'use client';

import Link from 'next/link';
import {
  Apple,
  ArrowRight,
  Building2,
  CheckCircle2,
  Download,
  Laptop,
  ShieldCheck,
  Smartphone,
  Terminal,
} from 'lucide-react';
import type { AppReleasePlatform } from '@/lib/contracts';
import { formatBytes } from '@/lib/formatters';
import type { DistributionInfo, PublicThemeTokens } from '../data/public-site-data';
import { getPlatformDistributionEntry } from '../hooks/use-device-detection';

function installerBadgeText(
  platform: AppReleasePlatform,
  installerType?: string | null
): string {
  const ext = (installerType || '').toLowerCase();
  if (platform === 'android') return 'Direct APK + Play AAB';
  if (platform === 'windows') {
    return ext === 'exe' || ext === 'msi'
      ? 'Direct Setup Installer (.exe)'
      : 'Windows Desktop App (.zip)';
  }
  if (platform === 'linux') {
    return ext === 'deb'
      ? 'Desktop App Package (.deb)'
      : ext === 'appimage'
        ? 'AppImage'
        : 'Linux Desktop App (.tar.gz)';
  }
  if (platform === 'macos') return 'macOS Universal (.dmg)';
  return 'iOS & iPadOS App Store';
}

export function ProductShowcaseGrid({
  distribution,
  t,
  selectedPlatform,
  onSelectPlatform,
  showSectionHeader = true,
}: {
  distribution: DistributionInfo;
  t: PublicThemeTokens;
  selectedPlatform?: AppReleasePlatform;
  onSelectPlatform?: (platform: AppReleasePlatform) => void;
  showSectionHeader?: boolean;
}) {
  const clientApps: Array<{
    key: AppReleasePlatform;
    name: string;
    subtitle: string;
    highlights: string[];
    icon: typeof Smartphone;
    accentClass: string;
  }> = [
    {
      key: 'android',
      name: 'SKAVIA Android App',
      subtitle: 'Phones & Tablets (Android 7.0+)',
      highlights: ['Instant Service Requests & OTP', 'bKash, Nagad & Card Checkout', 'Live Chat & Real-Time Tracking'],
      icon: Smartphone,
      accentClass: 'text-emerald-600 dark:text-emerald-400 bg-emerald-500/10 border-emerald-500/25',
    },
    {
      key: 'windows',
      name: 'SKAVIA Windows App',
      subtitle: 'Windows 10 & 11 (x64 & ARM64)',
      highlights: ['Full Desktop Client Workspace', 'Turnkey Projects & Quotations', 'PDF Receipts & Browser Checkout'],
      icon: Laptop,
      accentClass: 'text-blue-600 dark:text-sky-400 bg-blue-500/10 border-blue-500/25',
    },
    {
      key: 'linux',
      name: 'SKAVIA Linux App',
      subtitle: 'Ubuntu, Debian & GTK3 x64',
      highlights: ['Native GTK3 Desktop Runtime', 'Applications Menu Launcher (.deb)', 'Unified Realtime & Escrow Access'],
      icon: Terminal,
      accentClass: 'text-teal-600 dark:text-teal-300 bg-teal-500/10 border-teal-500/25',
    },
    {
      key: 'macos',
      name: 'SKAVIA for Apple',
      subtitle: 'iPhone, iPad & macOS',
      highlights: ['iPad Adaptive NavigationRail', 'macOS App Sandbox Configured', 'Awaiting Apple Developer Signing'],
      icon: Apple,
      accentClass: 'text-amber-600 dark:text-amber-300 bg-amber-500/10 border-amber-500/25',
    },
  ];

  return (
    <div className="space-y-6">
      {showSectionHeader && (
        <div className="flex flex-col md:flex-row md:items-end justify-between gap-4">
          <div className="space-y-2 max-w-2xl">
            <span className="text-xs font-mono uppercase tracking-wider text-[var(--brand-primary)] dark:text-[#15E7CA] font-bold">
              SKAVIA Product &amp; App Suite
            </span>
            <h3 className={`text-2xl sm:text-3xl font-extrabold tracking-tight ${t.textPrimary}`}>
              Every SKAVIA App &amp; Service Platform in One Place
            </h3>
            <p className={`text-sm leading-relaxed ${t.textSecondary}`}>
              Choose your device app below or explore our 8 specialized service divisions across Bangladesh.
            </p>
          </div>
          <Link
            href="/services-catalog"
            className={`inline-flex items-center gap-2 self-start md:self-auto px-4 py-2.5 rounded-xl border ${t.railBorder} ${t.cardBg} text-xs font-semibold ${t.textPrimary} hover:border-blue-500/40 transition`}
          >
            <span>Explore Services Catalog</span>
            <ArrowRight className="h-3.5 w-3.5" />
          </Link>
        </div>
      )}

      <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-4 sm:gap-5">
        {clientApps.map((item) => {
          const entry = getPlatformDistributionEntry(distribution, item.key);
          const isAppleCard = item.key === 'macos';
          const iosEntry = getPlatformDistributionEntry(distribution, 'ios');
          const published = Boolean(entry?.published && entry?.downloadUrl);
          const sizeLabel =
            entry?.fileSizeBytes && entry.fileSizeBytes > 0
              ? formatBytes(entry.fileSizeBytes, 1)
              : null;
          const Icon = item.icon;
          const isSelected = selectedPlatform === item.key;

          return (
            <div
              key={item.key}
              className={`rounded-2xl border p-5 flex flex-col justify-between gap-4 transition-all ${
                isSelected
                  ? 'border-[var(--brand-primary)] ring-2 ring-[var(--brand-primary)]/15'
                  : t.railBorder
              } ${t.cardBg} shadow-sm hover:shadow-md`}
            >
              <div className="space-y-3">
                <div className="flex items-start justify-between gap-3">
                  <div className={`h-11 w-11 rounded-2xl border flex items-center justify-center shrink-0 ${item.accentClass}`}>
                    <Icon className="h-5 w-5" />
                  </div>
                  <span
                    className={`rounded-full px-2.5 py-0.5 text-[10px] font-mono font-bold border ${
                      published
                        ? 'bg-emerald-500/10 text-emerald-700 dark:text-emerald-300 border-emerald-500/25'
                        : 'bg-amber-500/10 text-amber-700 dark:text-amber-300 border-amber-500/25'
                    }`}
                  >
                    {published && entry?.version
                      ? `LIVE v${entry.version}`
                      : isAppleCard && !iosEntry?.published
                        ? 'APPLE SIGNING GATE'
                        : 'COMING SOON'}
                  </span>
                </div>

                <div>
                  <h4 className={`font-bold text-base ${t.textPrimary}`}>{item.name}</h4>
                  <p className={`text-xs ${t.textSecondary} mt-0.5`}>{item.subtitle}</p>
                </div>

                <div className="inline-flex items-center gap-1.5 text-[11px] font-mono text-neutral-500 dark:text-neutral-400">
                  <ShieldCheck className="h-3.5 w-3.5 text-teal-500 shrink-0" />
                  <span>
                    {installerBadgeText(item.key, entry?.installerType)}
                    {sizeLabel ? ` · ${sizeLabel}` : ''}
                  </span>
                </div>

                <ul className="space-y-1.5 pt-1">
                  {item.highlights.map((pt) => (
                    <li key={pt} className={`flex items-center gap-2 text-xs ${t.textSecondary}`}>
                      <CheckCircle2 className="h-3.5 w-3.5 text-[#3898EC] shrink-0" />
                      <span>{pt}</span>
                    </li>
                  ))}
                </ul>
              </div>

              <div className="pt-2 border-t border-[var(--border-subtle)]/70 flex items-center gap-2">
                {published && entry?.downloadUrl ? (
                  <a
                    href={entry.downloadUrl}
                    download={entry.fileName || undefined}
                    className="flex-1 inline-flex items-center justify-center gap-2 px-4 py-2.5 rounded-xl bg-[var(--brand-primary)] text-[var(--on-brand-primary)] hover:brightness-110 text-xs font-bold transition"
                  >
                    <Download className="h-3.5 w-3.5 shrink-0" />
                    <span>
                      {item.key === 'android'
                        ? 'Download APK'
                        : entry.installerType === 'exe' || entry.installerType === 'msi'
                          ? 'Download Installer (.exe)'
                          : entry.installerType === 'deb'
                            ? 'Download App (.deb)'
                            : 'Download Desktop App'}
                    </span>
                  </a>
                ) : onSelectPlatform ? (
                  <button
                    type="button"
                    onClick={() => onSelectPlatform(item.key)}
                    className={`flex-1 inline-flex items-center justify-center gap-2 px-4 py-2.5 rounded-xl border ${t.railBorder} text-xs font-semibold ${t.textPrimary} hover:border-blue-500/40 transition`}
                  >
                    <span>View Apple Readiness</span>
                    <ArrowRight className="h-3.5 w-3.5 shrink-0" />
                  </button>
                ) : (
                  <Link
                    href="/download"
                    className={`flex-1 inline-flex items-center justify-center gap-2 px-4 py-2.5 rounded-xl border ${t.railBorder} text-xs font-semibold ${t.textPrimary} hover:border-blue-500/40 transition`}
                  >
                    <span>Check Apple Status</span>
                    <ArrowRight className="h-3.5 w-3.5 shrink-0" />
                  </Link>
                )}

                {published && onSelectPlatform && (
                  <button
                    type="button"
                    onClick={() => onSelectPlatform(item.key)}
                    className={`px-3 py-2.5 rounded-xl border ${t.railBorder} text-[11px] font-semibold ${t.textSecondary} hover:text-[var(--brand-primary)] transition`}
                    title="Inspect SHA-256 & Install Steps"
                  >
                    Details
                  </button>
                )}
              </div>
            </div>
          );
        })}

        <div className={`rounded-2xl border p-5 flex flex-col justify-between gap-4 ${t.railBorder} ${t.cardBg} shadow-sm hover:shadow-md`}>
          <div className="space-y-3">
            <div className="flex items-start justify-between gap-3">
              <div className="h-11 w-11 rounded-2xl border flex items-center justify-center shrink-0 text-indigo-600 dark:text-indigo-400 bg-indigo-500/10 border-indigo-500/25">
                <Building2 className="h-5 w-5" />
              </div>
              <span className="rounded-full px-2.5 py-0.5 text-[10px] font-mono font-bold border bg-blue-500/10 text-blue-700 dark:text-blue-300 border-blue-500/25">
                8 DIVISIONS
              </span>
            </div>
            <div>
              <h4 className={`font-bold text-base ${t.textPrimary}`}>SKAVIA Service Divisions</h4>
              <p className={`text-xs ${t.textSecondary} mt-0.5`}>Home, Technical, Agri, Logistics, Digital &amp; More</p>
            </div>
            <ul className="space-y-1.5 pt-1">
              {[
                'Verified Specialists Across 8 Branches',
                'Turnkey Projects & Milestone Escrow',
                'Arrival Handshake 4-Digit OTP Protection',
              ].map((pt) => (
                <li key={pt} className={`flex items-center gap-2 text-xs ${t.textSecondary}`}>
                  <CheckCircle2 className="h-3.5 w-3.5 text-[#3898EC] shrink-0" />
                  <span>{pt}</span>
                </li>
              ))}
            </ul>
          </div>
          <div className="pt-2 border-t border-[var(--border-subtle)]/70">
            <Link
              href="/our-branches"
              className={`w-full inline-flex items-center justify-center gap-2 px-4 py-2.5 rounded-xl border ${t.railBorder} text-xs font-semibold ${t.textPrimary} hover:border-blue-500/40 transition`}
            >
              <span>Browse 8 SKAVIA Branches</span>
              <ArrowRight className="h-3.5 w-3.5 shrink-0" />
            </Link>
          </div>
        </div>

        <div className={`rounded-2xl border p-5 flex flex-col justify-between gap-4 ${t.railBorder} ${t.cardBg} shadow-sm hover:shadow-md`}>
          <div className="space-y-3">
            <div className="flex items-start justify-between gap-3">
              <div className="h-11 w-11 rounded-2xl border flex items-center justify-center shrink-0 text-purple-600 dark:text-purple-400 bg-purple-500/10 border-purple-500/25">
                <ShieldCheck className="h-5 w-5" />
              </div>
              <span className="rounded-full px-2.5 py-0.5 text-[10px] font-mono font-bold border bg-purple-500/10 text-purple-700 dark:text-purple-300 border-purple-500/25">
                4 ADMIN PORTALS
              </span>
            </div>
            <div>
              <h4 className={`font-bold text-base ${t.textPrimary}`}>Enterprise Operations Control</h4>
              <p className={`text-xs ${t.textSecondary} mt-0.5`}>Super Admin, Company, Branch &amp; Staff Governance</p>
            </div>
            <ul className="space-y-1.5 pt-1">
              {[
                'Branch-Isolated KYC & Service Dispatch',
                'Double-Entry Ledger & Maker-Checker Payouts',
                'WebAuthn Passkeys & Real-Time Audit Logs',
              ].map((pt) => (
                <li key={pt} className={`flex items-center gap-2 text-xs ${t.textSecondary}`}>
                  <CheckCircle2 className="h-3.5 w-3.5 text-[#3898EC] shrink-0" />
                  <span>{pt}</span>
                </li>
              ))}
            </ul>
          </div>
          <div className="pt-2 border-t border-[var(--border-subtle)]/70">
            <Link
              href="/business"
              className={`w-full inline-flex items-center justify-center gap-2 px-4 py-2.5 rounded-xl border ${t.railBorder} text-xs font-semibold ${t.textPrimary} hover:border-blue-500/40 transition`}
            >
              <span>View Business Solutions</span>
              <ArrowRight className="h-3.5 w-3.5 shrink-0" />
            </Link>
          </div>
        </div>
      </div>
    </div>
  );
}
