'use client';

import { useCallback, useEffect, useState } from 'react';
import { AdminApiError, apiFetch } from '@/lib/api-client';
import type { AppReleasePlatform } from '@/lib/contracts';
import type { AppReleaseAnalyticsDto, AppReleaseDto, ReleaseSigningPolicyDto } from '@/lib/types';
import { type PendingReleaseConfirm } from './ReleaseDetailDrawer';
import { compareSemver, formatBytes } from '@/lib/formatters';

type ReleaseTab = 'releases' | 'publish' | 'analytics' | 'readiness';

/** What ReleasesScreen knows and does; the screen itself only lays it out. */
export function useReleases() {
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
    missingAndroidTag?: string | null;
  } | null>(null);

  const [missingAndroidTag, setMissingAndroidTag] = useState<string | null>(null);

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

      setMissingAndroidTag(ghRes.status === 'fulfilled' ? ghRes.value?.missingAndroidTag ?? null : null);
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

  return {
    tab,
    setTab,
    platformFilter,
    setPlatformFilter,
    publishPlatform,
    setPublishPlatform,
    currentByPlatform,
    channelFilter,
    setChannelFilter,
    showArchivedHistory,
    setShowArchivedHistory,
    releases,
    currentStable,
    signingPolicy,
    setSigningPolicy,
    analytics,
    selectedRelease,
    setSelectedRelease,
    pendingConfirm,
    setPendingConfirm,
    actionLoading,
    editingPolicy,
    setEditingPolicy,
    policyPackage,
    setPolicyPackage,
    policyCertPin,
    setPolicyCertPin,
    policySaving,
    banner,
    setBanner,
    loading,
    error,
    githubRelease,
    missingAndroidTag,
    confirmPublishLatest,
    setConfirmPublishLatest,
    oneStepPublishing,
    loadReleases,
    handleConfirmedAction,
    handleOneStepPublishLatest,
    handleSavePolicy,
    latestOverall,
    activeReleases,
    archivedOrOldCount,
    filteredReleases,
    isGithubPending,
  };
}
