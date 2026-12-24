'use client';

import { useCallback, useEffect, useState } from 'react';
import dynamic from 'next/dynamic';
import {
  CheckCircle2,
  KeyRound,
  Layers,
  PackageCheck,
  RefreshCw,
  ShieldCheck,
  Sparkles,
  UploadCloud,
} from 'lucide-react';
import { AdminApiError, apiFetch } from '@/lib/api-client';
import { formatDateTime } from '@/lib/formatters';
import type { AppReleasePlatform } from '@/lib/contracts';
import type {
  AppReleaseAnalyticsDto,
  AppReleaseDto,
  ReleaseSigningPolicyDto,
} from '@/lib/types';
import { ConfirmModal } from '@/components/ui/ConfirmModal';
import { DataTable, type TableColumn } from '@/components/ui/DataTable';
import { KpiCard } from '@/components/ui/KpiCard';
import { ErrorPanel, LoadingPanel } from '@/components/ui/StatePanels';
import { StatusBadge } from '@/components/ui/StatusBadge';
import {
  ReleaseDetailDrawer,
  type PendingReleaseConfirm,
} from './ReleaseDetailDrawer';
import { compareSemver, formatBytes, shortFingerprint } from '@/lib/formatters';

const PublishReleasePanel = dynamic(
  () => import('./PublishReleasePanel').then((m) => m.PublishReleasePanel),
  { loading: () => <LoadingPanel /> }
);

const ReleaseAnalyticsPanel = dynamic(
  () => import('./ReleaseAnalyticsPanel').then((m) => m.ReleaseAnalyticsPanel),
  { loading: () => <LoadingPanel /> }
);

const ReleaseReadinessPanel = dynamic(
  () => import('./ReleaseReadinessPanel').then((m) => m.ReleaseReadinessPanel),
  { loading: () => <LoadingPanel /> }
);

type ReleaseTab = 'releases' | 'publish' | 'analytics' | 'readiness';

export default function ReleasesScreen() {
  const [tab, setTab] = useState<ReleaseTab>('releases');
  const [platformFilter, setPlatformFilter] = useState<'all' | AppReleasePlatform>('all');
  const [publishPlatform, setPublishPlatform] = useState<'android' | 'windows' | 'linux' | 'macos'>('android');
  const [currentByPlatform, setCurrentByPlatform] = useState<Partial<Record<AppReleasePlatform, AppReleaseDto | null>>>({});
  const [channelFilter, setChannelFilter] = useState<'all' | 'stable' | 'beta' | 'internal'>('all');
  const [showArchivedHistory, setShowArchivedHistory] = useState(false);
  const [releases, setReleases] = useState<AppReleaseDto[]>([]);
  const [currentStable, setCurrentStable] = useState<AppReleaseDto | null>(null);
  const [signingPolicy, setSigningPolicy] = useState<ReleaseSigningPolicyDto | null>(null);
  const [analytics, setAnalytics] = useState<AppReleaseAnalyticsDto | null>(null);

  const [selectedRelease, setSelectedRelease] = useState<AppReleaseDto | null>(null);
  const [pendingConfirm, setPendingConfirm] = useState<PendingReleaseConfirm | null>(null);
  const [actionLoading, setActionLoading] = useState(false);

  const [editingPolicy, setEditingPolicy] = useState(false);
  const [policyPackage, setPolicyPackage] = useState('com.example.skavia');
  const [policyCertPin, setPolicyCertPin] = useState('');
  const [policySaving, setPolicySaving] = useState(false);

  const [banner, setBanner] = useState<string | null>(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);

  const [githubRelease, setGithubRelease] = useState<{
    available: boolean;
    tagName?: string;
    versionName?: string;
    apkUrl?: string;
    fileName?: string;
    fileSizeBytes?: number | null;
    publishedAt?: string | null;
    releaseNotes?: string;
    assetsByPlatform?: Partial<Record<'android' | 'windows' | 'linux' | 'macos', { platform: string; url: string; fileName: string; fileSizeBytes: number | null }>>;
    androidVariants?: Array<{ arch: string; fileName: string; url: string; fileSizeBytes: number | null }>;
    aabAsset?: { fileName: string; url: string; fileSizeBytes: number | null } | null;
    ciRun?: { runId: number; runNumber: number; status: string; conclusion: string | null; headBranch: string; headSha: string; createdAt: string; htmlUrl: string } | null;
    pendingPermanentAsset?: boolean;
  } | null>(null);
  const [confirmPublishLatest, setConfirmPublishLatest] = useState(false);
  const [oneStepPublishing, setOneStepPublishing] = useState(false);

  const loadReleases = useCallback(async () => {
    setLoading(true);
    setError(null);
    try {
      const [res, ghRes] = await Promise.allSettled([
        apiFetch<{
          releases: AppReleaseDto[];
          currentStable: AppReleaseDto | null;
          currentByPlatform?: Partial<Record<AppReleasePlatform, AppReleaseDto | null>>;
          signingPolicy: ReleaseSigningPolicyDto;
          analytics: AppReleaseAnalyticsDto;
        }>('/api/admin/releases'),
        fetch('/api/admin/releases/github-latest', { credentials: 'include' }).then((r) =>
          r.ok ? r.json() : null
        ),
      ]);

      if (res.status === 'fulfilled') {
        setReleases(res.value.releases);
        setCurrentStable(res.value.currentStable);
        setCurrentByPlatform(res.value.currentByPlatform ?? {});
        setSigningPolicy(res.value.signingPolicy);
        setAnalytics(res.value.analytics);
        setPolicyPackage(res.value.signingPolicy.expectedPackageName);
        setPolicyCertPin(res.value.signingPolicy.pinnedSigningCertSha256 ?? '');

        setSelectedRelease((prev) =>
          prev ? res.value.releases.find((r) => r.release_id === prev.release_id) ?? null : null
        );
      } else {
        throw res.reason;
      }

      if (ghRes.status === 'fulfilled' && ghRes.value?.available) {
        setGithubRelease(ghRes.value);
      } else {
        setGithubRelease(null);
      }
    } catch (err) {
      setError(
        err instanceof AdminApiError ? err.message : 'Failed loading app release management console.'
      );
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    void loadReleases();
  }, [loadReleases]);

  async function handleConfirmedAction(reason: string) {
    if (!pendingConfirm) return;
    setActionLoading(true);
    setError(null);
    setBanner(null);

    const { release, action } = pendingConfirm;
    try {
      if (action === 'delete') {
        await apiFetch(`/api/admin/releases/${release.release_id}`, {
          method: 'DELETE',
        });
        setSelectedRelease(null);
        setBanner(
          `Deleted release v${release.version_name} (#${release.build_number}) and freed ${formatBytes(release.file_size_bytes)} from storage.`
        );
      } else {
        const payload: Record<string, unknown> =
          action === 'publish'
            ? {
                action: 'publish',
                notifyUsers: release.notify_users,
                confirmed: true,
              }
            : action === 'suspend'
              ? {
                  action: 'suspend',
                  reason: reason.trim(),
                  confirmed: true,
                }
              : action === 'rollback'
                ? {
                    action: 'rollback',
                    targetReleaseId: release.release_id,
                    reason: reason.trim(),
                    confirmed: true,
                  }
                : action === 'archive'
                  ? {
                      action: 'archive',
                      confirmed: true,
                    }
                  : {
                      action: 'validate',
                    };

        const res = await apiFetch<{ release: AppReleaseDto; notifiedUsersCount?: number }>(
          `/api/admin/releases/${release.release_id}/action`,
          {
            method: 'POST',
            body: JSON.stringify(payload),
          }
        );
        setSelectedRelease(res.release);
        const notifyNote =
          typeof res.notifiedUsersCount === 'number' && res.notifiedUsersCount > 0
            ? ` Notified ${res.notifiedUsersCount} active user accounts.`
            : '';
        setBanner(
          `Release v${res.release.version_name} (#${res.release.build_number}) transitioned via "${action}".${notifyNote}`
        );
      }

      setPendingConfirm(null);
      await loadReleases();
    } catch (err) {
      if (err instanceof AdminApiError && err.code === 'STEP_UP_REQUIRED') {
        setError('Step-Up verification opened. Complete verification and retry the action.');
      } else {
        setError(err instanceof AdminApiError ? err.message : 'Failed executing release lifecycle action.');
      }
      setPendingConfirm(null);
    } finally {
      setActionLoading(false);
    }
  }

  async function handleOneStepPublishLatest() {
    if (!githubRelease?.available || !githubRelease.apkUrl) return;
    setOneStepPublishing(true);
    setError(null);
    setBanner(null);
    try {
      const inspectedRes = await apiFetch<{
        inspected: {
          packageName: string;
          versionName: string;
          buildNumber: number;
          fileName: string;
          sha256Checksum: string;
          signingCertSha256: string | null;
        };
      }>('/api/admin/releases/inspect', {
        method: 'POST',
        body: JSON.stringify({
          platform: 'android',
          storagePath: githubRelease.apkUrl,
          fileName: githubRelease.fileName || 'skavia-latest.apk',
        }),
      });
      const meta = inspectedRes.inspected;
      const minSupported = Math.max(1, currentStable?.min_supported_build ?? 1);
      const createdRes = await apiFetch<{ release: AppReleaseDto }>('/api/admin/releases', {
        method: 'POST',
        body: JSON.stringify({
          platform: 'android',
          storagePath: githubRelease.apkUrl,
          fileName: meta.fileName || githubRelease.fileName || 'skavia-latest.apk',
          channel: 'stable',
          versionName: meta.versionName,
          buildNumber: meta.buildNumber,
          minSupportedBuild: minSupported,
          releaseNotes:
            githubRelease.releaseNotes?.trim() && githubRelease.releaseNotes.trim().length >= 10
              ? githubRelease.releaseNotes.trim()
              : `SKAVIA Android v${meta.versionName} (Build #${meta.buildNumber}) verified release.`,
          isMandatory: false,
          notifyUsers: true,
          allowInitialSigningPin: !signingPolicy?.pinnedSigningCertSha256,
        }),
      });
      const idempotencyKey = `one-step-${createdRes.release.release_id}-${meta.buildNumber}`;
      const publishedRes = await apiFetch<{ release: AppReleaseDto; notifiedUsersCount: number }>(
        `/api/admin/releases/${createdRes.release.release_id}/action`,
        {
          method: 'POST',
          body: JSON.stringify({
            action: 'publish',
            notifyUsers: true,
            confirmed: true,
            idempotencyKey,
          }),
        }
      );
      setConfirmPublishLatest(false);
      setBanner(
        `Published SKAVIA v${publishedRes.release.version_name} (#${publishedRes.release.build_number}) to production. Previous release archived cleanly.`
      );
      await loadReleases();
    } catch (err) {
      setError(
        err instanceof AdminApiError
          ? err.message
          : 'Failed verifying and publishing the latest GitHub release.'
      );
      setConfirmPublishLatest(false);
    } finally {
      setOneStepPublishing(false);
    }
  }

  async function handleSavePolicy(e: React.FormEvent) {
    e.preventDefault();
    setPolicySaving(true);
    setError(null);
    setBanner(null);
    try {
      const cleanedPin = policyCertPin.trim().toLowerCase();
      if (!/^[a-f0-9]{64}$/.test(cleanedPin)) {
        setError('Signing certificate fingerprint must be a 64-character lowercase SHA-256 hex digest.');
        setPolicySaving(false);
        return;
      }
      await apiFetch<{ signingPolicy: ReleaseSigningPolicyDto }>(
        '/api/admin/releases/signing-policy',
        {
          method: 'POST',
          body: JSON.stringify({
            expectedPackageName: policyPackage.trim(),
            pinnedSigningCertSha256: cleanedPin,
            confirmed: true,
          }),
        }
      );
      setEditingPolicy(false);
      setBanner('Updated Android APK identity & signing certificate pin policy.');
      await loadReleases();
    } catch (err) {
      setError(
        err instanceof AdminApiError
          ? err.message
          : 'Failed updating release signing certificate policy.'
      );
    } finally {
      setPolicySaving(false);
    }
  }

  const latestOverall = releases[0] ?? null;
  const activeReleases = releases.filter(
    (r) =>
      (r.is_current && r.status === 'published') ||
      r.status === 'draft' ||
      r.status === 'validated'
  );
  const archivedOrOldCount = releases.length - activeReleases.length;
  const scopedReleases = showArchivedHistory ? releases : activeReleases;
  const filteredReleases = scopedReleases.filter((r) => {
    const channelOk = channelFilter === 'all' || r.channel === channelFilter;
    const platformOk = platformFilter === 'all' || r.platform === platformFilter;
    return channelOk && platformOk;
  });

  const githubIsNewerThanCurrent = Boolean(
    githubRelease?.available &&
    githubRelease.versionName &&
    compareSemver(githubRelease.versionName, currentStable?.version_name) > 0 &&
    !releases.some(
      (r) => r.version_name === githubRelease.versionName && r.status === 'published'
    )
  );

  const isGithubPending = githubIsNewerThanCurrent;

  const columns: TableColumn<AppReleaseDto>[] = [
    {
      key: 'version',
      header: 'Version & Build',
      render: (r) => (
        <div>
          <div className="flex items-center gap-2">
            <span className="rounded bg-slate-200 dark:bg-slate-800 px-1.5 py-0.5 text-[10px] font-bold uppercase tracking-wider">
              {r.platform}
            </span>
            <span className="font-semibold">v{r.version_name}</span>
            <span className="font-mono-code text-xs" style={{ color: 'var(--text-muted)' }}>
              #{r.build_number}
            </span>
            {r.is_current && (
              <span className="rounded-full bg-blue-600/15 text-blue-600 dark:text-sky-400 px-2 py-0.5 text-[10px] font-bold uppercase tracking-wider">
                Live
              </span>
            )}
          </div>
          <p className="text-[11px] font-mono-code" style={{ color: 'var(--text-muted)' }}>
            {r.package_name}
          </p>
        </div>
      ),
    },
    {
      key: 'channel',
      header: 'Channel',
      render: (r) => (
        <span className="rounded-md border px-2 py-0.5 text-xs font-medium capitalize" style={{ borderColor: 'var(--border-subtle)' }}>
          {r.channel}
        </span>
      ),
    },
    {
      key: 'status',
      header: 'Status',
      render: (r) => <StatusBadge status={r.status} />,
    },
    {
      key: 'policy',
      header: 'Update Policy',
      render: (r) => (
        <div className="text-xs">
          <span className={r.is_mandatory ? 'font-semibold text-red-600 dark:text-red-400' : ''}>
            {r.is_mandatory ? 'Mandatory' : 'Optional'}
          </span>
          <p className="text-[11px]" style={{ color: 'var(--text-muted)' }}>
            Min supported build #{r.min_supported_build}
          </p>
        </div>
      ),
    },
    {
      key: 'binary',
      header: 'APK Size & Checksum',
      render: (r) => (
        <div className="text-xs">
          <span>{formatBytes(r.file_size_bytes)}</span>
          <p className="text-[11px] font-mono-code" style={{ color: 'var(--text-muted)' }}>
            {shortFingerprint(r.sha256_checksum, 10, 6)}
          </p>
        </div>
      ),
    },
    {
      key: 'published',
      header: 'Published',
      render: (r) => (
        <span className="text-xs" style={{ color: 'var(--text-secondary)' }}>
          {r.published_at ? formatDateTime(r.published_at) : `Draft ${formatDateTime(r.created_at)}`}
        </span>
      ),
    },
  ];

  return (
    <div className="space-y-6">
      <div className="flex flex-wrap items-center justify-between gap-4">
        <div>
          <h1 className="text-2xl font-bold tracking-tight">Multi-Platform App Release &amp; Distribution</h1>
          <p className="text-sm mt-1" style={{ color: 'var(--text-secondary)' }}>
            Super Admin lifecycle control across Android APK, Windows Desktop, Linux Desktop, and Apple targets.
          </p>
        </div>

        <div className="flex flex-wrap items-center gap-2">
          <button
            type="button"
            onClick={() => void loadReleases()}
            className="inline-flex items-center gap-1.5 rounded-lg border px-3 py-2 text-xs font-semibold hover:bg-slate-50 dark:hover:bg-slate-800/50"
            style={{ borderColor: 'var(--border-subtle)' }}
          >
            <RefreshCw className="h-3.5 w-3.5" />
            <span>Refresh</span>
          </button>
          <button
            type="button"
            onClick={() => setTab('publish')}
            className="inline-flex items-center gap-1.5 rounded-lg px-4 py-2 text-xs font-semibold text-white"
            style={{ backgroundColor: 'var(--brand-primary)', color: 'var(--on-brand-primary)' }}
          >
            <UploadCloud className="h-3.5 w-3.5" />
            <span>Publish New Release</span>
          </button>
        </div>
      </div>

      {githubRelease?.available && githubRelease.assetsByPlatform && (
        <div
          className="rounded-xl border p-4 space-y-3"
          style={{ backgroundColor: 'var(--bg-surface)', borderColor: 'var(--border-subtle)' }}
        >
          <div className="flex items-center justify-between gap-2 flex-wrap">
            <p className="text-xs font-bold uppercase tracking-wider text-emerald-700 dark:text-emerald-400">
              GitHub Release {githubRelease.tagName} Multi-Platform Assets Detected
            </p>
            <span className="text-[11px]" style={{ color: 'var(--text-muted)' }}>
              1-click import into Super Admin release lifecycle
            </span>
          </div>
          <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-2.5">
            {(['android', 'windows', 'linux', 'macos'] as const).map((plat) => {
              const asset = githubRelease.assetsByPlatform?.[plat];
              const livePlat = currentByPlatform?.[plat];
              const isPublishedVersion = Boolean(
                livePlat && githubRelease.versionName && livePlat.version_name === githubRelease.versionName
              );
              return (
                <div
                  key={plat}
                  className="rounded-lg border p-3 flex flex-col justify-between gap-2 text-xs"
                  style={{ backgroundColor: 'var(--bg-canvas)', borderColor: 'var(--border-subtle)' }}
                >
                  <div>
                    <div className="flex items-center justify-between gap-1">
                      <span className="font-bold uppercase">{plat}</span>
                      <span
                        className={`rounded-full px-2 py-0.5 text-[10px] font-semibold ${
                          isPublishedVersion
                            ? 'bg-emerald-500/15 text-emerald-700 dark:text-emerald-300'
                            : asset
                              ? 'bg-blue-500/15 text-blue-700 dark:text-blue-300'
                              : 'bg-slate-500/15 text-slate-600 dark:text-slate-400'
                        }`}
                      >
                        {isPublishedVersion ? 'Live' : asset ? 'Ready on GitHub' : 'Not Attached'}
                      </span>
                    </div>
                    <p className="text-[11px] mt-1 truncate" style={{ color: 'var(--text-muted)' }}>
                      {asset ? `${asset.fileName}${asset.fileSizeBytes ? ` · ${formatBytes(asset.fileSizeBytes)}` : ''}` : 'Run GitHub workflow to build'}
                    </p>
                  </div>
                  {asset && !isPublishedVersion && (
                    <button
                      type="button"
                      onClick={() => {
                        setPublishPlatform(plat);
                        setTab('publish');
                      }}
                      className="rounded-md px-2.5 py-1.5 text-[11px] font-semibold text-white text-center"
                      style={{ backgroundColor: 'var(--brand-primary)', color: 'var(--on-brand-primary)' }}
                    >
                      Review &amp; Publish {plat.toUpperCase()}
                    </button>
                  )}
                </div>
              );
            })}
          </div>
        </div>
      )}

      {/* Centralized Release Control Center: Current Production vs Latest Eligible Build */}
      <div className="grid grid-cols-1 lg:grid-cols-2 gap-4">
        <div
          className="rounded-xl border p-5 space-y-3"
          style={{ backgroundColor: 'var(--bg-surface)', borderColor: 'var(--border-subtle)' }}
        >
          <div className="flex items-center justify-between gap-2">
            <span className="text-xs font-bold uppercase tracking-wider" style={{ color: 'var(--text-muted)' }}>
              Current Production Release (Android)
            </span>
            {currentStable ? <StatusBadge status={currentStable.status} /> : null}
          </div>
          {currentStable ? (
            <>
              <div className="flex flex-wrap items-baseline gap-2">
                <span className="text-2xl font-extrabold">v{currentStable.version_name}</span>
                <span className="font-mono-code text-xs px-2 py-0.5 rounded bg-slate-200 dark:bg-slate-800">
                  Build #{currentStable.build_number}
                </span>
                <span className="text-xs font-semibold">
                  {currentStable.is_mandatory ? 'Mandatory Update' : 'Optional Update'}
                </span>
              </div>
              <p className="text-xs" style={{ color: 'var(--text-secondary)' }}>
                Published: {formatDateTime(currentStable.published_at)} · Size: {formatBytes(currentStable.file_size_bytes)} · Arch: {currentStable.arch || 'universal'}
              </p>
              <p className="text-xs line-clamp-2" style={{ color: 'var(--text-muted)' }}>
                {currentStable.release_notes}
              </p>
            </>
          ) : (
            <p className="text-sm" style={{ color: 'var(--text-muted)' }}>
              No active production Android release published yet.
            </p>
          )}
        </div>

        <div
          className="rounded-xl border p-5 space-y-3"
          style={{
            backgroundColor: isGithubPending ? 'rgba(16, 185, 129, 0.06)' : 'var(--bg-surface)',
            borderColor: isGithubPending ? '#10b981' : 'var(--border-subtle)',
          }}
        >
          <div className="flex items-center justify-between gap-2">
            <span className="text-xs font-bold uppercase tracking-wider" style={{ color: 'var(--text-muted)' }}>
              Latest Eligible Build (GitHub + CI)
            </span>
            {githubRelease?.ciRun ? (
              <span className="text-[11px] font-semibold px-2 py-0.5 rounded-full border" style={{ borderColor: 'var(--border-subtle)' }}>
                CI #{githubRelease.ciRun.runNumber} · {githubRelease.ciRun.conclusion || githubRelease.ciRun.status}
              </span>
            ) : null}
          </div>
          {githubRelease?.available ? (
            <>
              <div className="flex flex-wrap items-baseline gap-2">
                <span className="text-xl font-bold">
                  {githubRelease.tagName || `v${githubRelease.versionName}`}
                </span>
                {typeof githubRelease.fileSizeBytes === 'number' && (
                  <span className="text-xs" style={{ color: 'var(--text-muted)' }}>
                    {formatBytes(githubRelease.fileSizeBytes)}
                  </span>
                )}
                {githubRelease.androidVariants && githubRelease.androidVariants.length > 0 && (
                  <span className="text-[11px] font-mono-code" style={{ color: 'var(--text-secondary)' }}>
                    APKs: {githubRelease.androidVariants.map((v) => v.arch).join(', ')}
                  </span>
                )}
              </div>
              {githubRelease.ciRun && (
                <p className="text-[11px] font-mono-code" style={{ color: 'var(--text-muted)' }}>
                  Branch: {githubRelease.ciRun.headBranch} · Commit: {githubRelease.ciRun.headSha.slice(0, 7)}
                  {githubRelease.aabAsset ? ` · AAB: ${githubRelease.aabAsset.fileName}` : ''}
                </p>
              )}
              <div className="flex flex-wrap items-center gap-2 pt-1">
                {isGithubPending ? (
                  <button
                    type="button"
                    disabled={oneStepPublishing}
                    onClick={() => setConfirmPublishLatest(true)}
                    className="inline-flex items-center gap-2 rounded-lg px-4 py-2 text-xs font-semibold text-white transition shadow-sm hover:opacity-95 disabled:opacity-50"
                    style={{ backgroundColor: 'var(--brand-primary)', color: 'var(--on-brand-primary)' }}
                  >
                    <Sparkles className="h-4 w-4" />
                    <span>{oneStepPublishing ? 'Publishing...' : 'Publish Latest Release'}</span>
                  </button>
                ) : (
                  <span className="text-xs font-medium text-emerald-700 dark:text-emerald-400">
                    Current production is already up to date with {githubRelease.tagName || `v${githubRelease.versionName}`}.
                  </span>
                )}
                {githubRelease.pendingPermanentAsset && (
                  <span className="text-[11px] text-amber-600 dark:text-amber-400">
                    Newer CI run detected without permanent GitHub Release asset yet.
                  </span>
                )}
              </div>
            </>
          ) : (
            <p className="text-xs" style={{ color: 'var(--text-muted)' }}>
              No permanent GitHub Release APK detected yet. Trigger the release workflow with permanent release publishing enabled or use Custom Upload.
            </p>
          )}
        </div>
      </div>


      <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
        <KpiCard
          label="Live Stable Version"
          value={currentStable ? `v${currentStable.version_name}` : 'None Published'}
          subtitle={
            currentStable
              ? `Build #${currentStable.build_number} · ${formatBytes(currentStable.file_size_bytes)}`
              : 'Publish an APK to activate website & app downloads'
          }
          icon={<PackageCheck className="h-4 w-4" />}
          tone="royal"
        />
        <KpiCard
          label="Minimum Supported Build"
          value={currentStable ? `#${currentStable.min_supported_build}` : '—'}
          subtitle={
            currentStable
              ? currentStable.is_mandatory
                ? 'Active mandatory upgrade gate'
                : 'Optional upgrade available'
              : 'No active version floor'
          }
          icon={<ShieldCheck className="h-4 w-4" />}
          tone={currentStable?.is_mandatory ? 'danger' : 'aqua'}
        />
        <KpiCard
          label="Latest Uploaded Build"
          value={latestOverall ? `v${latestOverall.version_name} (#${latestOverall.build_number})` : '—'}
          subtitle={latestOverall ? `${latestOverall.channel} · ${latestOverall.status}` : '0 releases uploaded'}
          icon={<Layers className="h-4 w-4" />}
          tone="sky"
        />
        <KpiCard
          label="Active & Archive Count"
          value={activeReleases.length}
          subtitle={`${releases.filter((r) => r.status === 'published' && r.is_current).length} live · ${archivedOrOldCount} archived`}
          icon={<KeyRound className="h-4 w-4" />}
          tone="neutral"
        />
      </div>

      {/* Signing Certificate & Package Identity Pin Policy */}
      <div
        className="rounded-xl border p-4 flex flex-wrap items-center justify-between gap-4"
        style={{ backgroundColor: 'var(--bg-surface)', borderColor: 'var(--border-subtle)' }}
      >
        <div className="space-y-1 text-xs">
          <p className="font-semibold flex items-center gap-1.5">
            <KeyRound className="h-4 w-4 text-blue-600" />
            <span>Android Package &amp; Signing Certificate Pin</span>
          </p>
          <p style={{ color: 'var(--text-secondary)' }}>
            Package ID:{' '}
            <span className="font-mono-code font-semibold">
              {signingPolicy?.expectedPackageName ?? 'com.example.skavia'}
            </span>{' '}
            · Pinned Cert SHA-256:{' '}
            <span className="font-mono-code font-semibold">
              {signingPolicy?.pinnedSigningCertSha256
                ? shortFingerprint(signingPolicy.pinnedSigningCertSha256, 16, 12)
                : 'Unpinned (will lock on first verified release)'}
            </span>
          </p>
        </div>
        <button
          type="button"
          onClick={() => setEditingPolicy((prev) => !prev)}
          className="rounded-lg border px-3 py-1.5 text-xs font-semibold hover:bg-slate-50 dark:hover:bg-slate-800/50"
          style={{ borderColor: 'var(--border-subtle)' }}
        >
          {editingPolicy ? 'Close Policy Editor' : 'Configure Signing Pin'}
        </button>
      </div>

      {editingPolicy && (
        <form
          onSubmit={handleSavePolicy}
          className="rounded-xl border p-5 space-y-4"
          style={{ backgroundColor: 'var(--bg-surface)', borderColor: 'var(--border-subtle)' }}
        >
          <h2 className="text-sm font-semibold">Update Signing Verification Policy</h2>
          <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
            <div>
              <label className="block text-xs font-semibold uppercase tracking-wider mb-1">
                Expected Android Application ID
              </label>
              <input
                type="text"
                required
                value={policyPackage}
                onChange={(e) => setPolicyPackage(e.target.value)}
                className="w-full rounded-lg border px-3 py-2 text-sm font-mono-code"
                style={{ backgroundColor: 'var(--bg-canvas)', borderColor: 'var(--border-subtle)' }}
              />
            </div>
            <div>
              <label className="block text-xs font-semibold uppercase tracking-wider mb-1">
                Pinned Signing Certificate SHA-256 (64 hex chars, required)
              </label>
              <input
                type="text"
                required
                value={policyCertPin}
                onChange={(e) => setPolicyCertPin(e.target.value)}
                placeholder="Enter 64-char SHA-256 hex fingerprint from your upload keystore"
                className="w-full rounded-lg border px-3 py-2 text-xs font-mono-code"
                style={{ backgroundColor: 'var(--bg-canvas)', borderColor: 'var(--border-subtle)' }}
              />
            </div>
          </div>
          <div className="flex justify-end gap-2">
            <button
              type="button"
              onClick={() => setEditingPolicy(false)}
              className="rounded-lg border px-3 py-2 text-xs font-medium"
              style={{ borderColor: 'var(--border-subtle)' }}
            >
              Cancel
            </button>
            <button
              type="submit"
              disabled={policySaving}
              className="rounded-lg px-4 py-2 text-xs font-semibold text-white disabled:opacity-50"
              style={{ backgroundColor: 'var(--brand-primary)', color: 'var(--on-brand-primary)' }}
            >
              {policySaving ? 'Saving…' : 'Save Signing Policy'}
            </button>
          </div>
        </form>
      )}

      {banner && (
        <div className="rounded-xl border border-emerald-300 dark:border-emerald-800/70 bg-emerald-50 dark:bg-emerald-950/40 px-4 py-3 text-xs text-emerald-900 dark:text-emerald-200 flex items-center justify-between gap-2">
          <span className="flex items-center gap-2">
            <CheckCircle2 className="h-4 w-4 shrink-0" />
            {banner}
          </span>
          <button type="button" onClick={() => setBanner(null)} className="font-semibold underline">
            Dismiss
          </button>
        </div>
      )}

      {error && <ErrorPanel message={error} onRetry={() => void loadReleases()} />}

      <div className="flex flex-wrap items-center justify-between gap-3">
        <div className="flex flex-wrap gap-2">
          {(
            [
              ['releases', `Active Release (${activeReleases.length})`],
              ['publish', 'Publish New APK'],
              ['analytics', 'Update Telemetry'],
              ['readiness', 'Launch Readiness & Platforms'],
            ] as const
          ).map(([key, label]) => (
            <button
              key={key}
              type="button"
              onClick={() => setTab(key)}
              className={`rounded-lg px-3.5 py-2 text-xs font-semibold border ${
                tab === key ? 'bg-blue-700 text-white border-blue-700' : ''
              }`}
              style={tab !== key ? { borderColor: 'var(--border-subtle)' } : undefined}
            >
              {label}
            </button>
          ))}
        </div>

        {tab === 'releases' && (
          <div className="flex flex-wrap items-center gap-1.5 text-xs">
            {(['all', 'android', 'windows', 'linux', 'macos'] as const).map((plat) => (
              <button
                key={plat}
                type="button"
                onClick={() => setPlatformFilter(plat)}
                className={`rounded-md px-2.5 py-1 uppercase text-[11px] font-semibold border ${
                  platformFilter === plat ? 'bg-blue-700 text-white border-blue-700' : ''
                }`}
                style={platformFilter !== plat ? { borderColor: 'var(--border-subtle)' } : undefined}
              >
                {plat}
              </button>
            ))}
            <span className="h-4 w-px bg-slate-300 dark:bg-slate-700 mx-1" />
            {archivedOrOldCount > 0 && (
              <button
                type="button"
                onClick={() => setShowArchivedHistory((prev) => !prev)}
                className={`rounded-md px-2.5 py-1 border font-medium ${
                  showArchivedHistory ? 'bg-slate-800 text-white border-slate-800 dark:bg-slate-200 dark:text-slate-900' : ''
                }`}
                style={!showArchivedHistory ? { borderColor: 'var(--border-subtle)' } : undefined}
              >
                {showArchivedHistory
                  ? 'Active Only'
                  : `Old Releases (${archivedOrOldCount})`}
              </button>
            )}
            {(['all', 'stable', 'beta', 'internal'] as const).map((ch) => (
              <button
                key={ch}
                type="button"
                onClick={() => setChannelFilter(ch)}
                className={`rounded-md px-2.5 py-1 capitalize border ${
                  channelFilter === ch ? 'bg-slate-800 text-white border-slate-800 dark:bg-slate-200 dark:text-slate-900' : ''
                }`}
                style={channelFilter !== ch ? { borderColor: 'var(--border-subtle)' } : undefined}
              >
                {ch}
              </button>
            ))}
          </div>
        )}
      </div>

      {loading ? (
        <LoadingPanel />
      ) : tab === 'publish' ? (
        <PublishReleasePanel
          signingPolicy={signingPolicy}
          currentStable={currentStable}
          currentByPlatform={currentByPlatform}
          initialPlatform={publishPlatform}
          onSigningPolicyUpdated={(updatedPolicy) => {
            setSigningPolicy(updatedPolicy);
            setPolicyPackage(updatedPolicy.expectedPackageName);
            setPolicyCertPin(updatedPolicy.pinnedSigningCertSha256 ?? '');
          }}
          onCreated={({ release, notifiedUsersCount }) => {
            const msg =
              release.status === 'published'
                ? `Published v${release.version_name} (#${release.build_number}) to ${release.channel} channel.${notifiedUsersCount > 0 ? ` Notified ${notifiedUsersCount} user accounts.` : ''}`
                : `Saved validated draft v${release.version_name} (#${release.build_number}).`;
            setBanner(msg);
            setTab('releases');
            void loadReleases();
          }}
        />
      ) : tab === 'analytics' ? (
        <ReleaseAnalyticsPanel analytics={analytics} />
      ) : tab === 'readiness' ? (
        <ReleaseReadinessPanel />
      ) : (
        <DataTable
          columns={columns}
          rows={filteredReleases}
          rowKey={(r) => r.release_id}
          onRowClick={(r) => setSelectedRelease(r)}
        />
      )}

      <ReleaseDetailDrawer
        release={selectedRelease}
        onClose={() => setSelectedRelease(null)}
        onRequestAction={setPendingConfirm}
      />

      <ConfirmModal
        open={confirmPublishLatest}
        title="Confirm Publish Latest Release"
        description={`Verify & publish ${githubRelease?.tagName || `v${githubRelease?.versionName || ''}`} to Android stable production? Current live release (v${currentStable?.version_name || 'none'} #${currentStable?.build_number || 0}) will be archived automatically.`}
        confirmLabel={oneStepPublishing ? 'Verifying & Publishing...' : 'Publish Latest Release'}
        loading={oneStepPublishing}
        onCancel={() => setConfirmPublishLatest(false)}
        onConfirm={() => void handleOneStepPublishLatest()}
      />

      <ConfirmModal
        key={pendingConfirm ? `${pendingConfirm.release.release_id}-${pendingConfirm.action}` : 'closed'}
        open={Boolean(pendingConfirm)}
        title={pendingConfirm?.title ?? ''}
        description={pendingConfirm?.description ?? ''}
        confirmLabel={pendingConfirm?.confirmLabel ?? 'Confirm'}
        danger={pendingConfirm?.danger ?? false}
        requireReason={pendingConfirm?.requireReason ?? false}
        loading={actionLoading}
        onCancel={() => setPendingConfirm(null)}
        onConfirm={(reason) => void handleConfirmedAction(reason)}
      />
    </div>
  );
}

