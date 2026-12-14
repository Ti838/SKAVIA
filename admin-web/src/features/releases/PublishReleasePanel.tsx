'use client';

import { useEffect, useState } from 'react';
import {
  AlertTriangle,
  CheckCircle2,
  FileCheck2,
  Globe,
  KeyRound,
  Link as LinkIcon,
  Lock,
  ShieldAlert,
  Sparkles,
  UploadCloud,
} from 'lucide-react';
import type { AppReleaseChannel, AppReleasePlatform } from '@/lib/contracts';
import { AdminApiError, apiFetch } from '@/lib/api-client';
import { compareSemver, formatBytes, shortFingerprint } from '@/lib/formatters';
import { SakugaButton, SakugaProgress, useSakugaToast } from '@/components/sakuga';
import { sakugaCelebrate } from '@/lib/sakuga/sakuga-core';
import type { ApkInspectionSummaryDto, AppReleaseDto, ReleaseSigningPolicyDto } from '@/lib/types';

interface InspectApiResponse {
  inspected: ApkInspectionSummaryDto;
  signingPolicy: ReleaseSigningPolicyDto;
  compatibility: {
    canSaveDraft: boolean;
    requiresInitialPinConfirmation: boolean;
    blockers: string[];
    warnings: string[];
    highestExistingBuild: number;
  };
}

function uploadFileWithProgress(params: {
  file: File;
  storagePath: string;
  signedUploadUrl: string;
  onProgress: (percent: number) => void;
}): Promise<void> {
  return new Promise((resolve, reject) => {
    const xhr = new XMLHttpRequest();
    const isMemoryProxy = params.signedUploadUrl.startsWith('memory://');
    const targetUrl = isMemoryProxy
      ? `/api/admin/releases/upload-proxy?storagePath=${encodeURIComponent(params.storagePath)}`
      : params.signedUploadUrl;

    xhr.open('PUT', targetUrl);
    if (isMemoryProxy) {
      xhr.withCredentials = true;
      xhr.setRequestHeader('Content-Type', 'application/vnd.android.package-archive');
    } else {
      xhr.setRequestHeader('x-upsert', 'false');
    }

    xhr.upload.onprogress = (ev) => {
      if (ev.lengthComputable && ev.total > 0) {
        const pct = Math.min(100, Math.round((ev.loaded / ev.total) * 100));
        params.onProgress(pct);
      }
    };

    xhr.onload = () => {
      if (xhr.status >= 200 && xhr.status < 300) {
        params.onProgress(100);
        resolve();
        return;
      }
      let message = `APK upload failed (HTTP ${xhr.status}).`;
      try {
        const parsed = JSON.parse(xhr.responseText) as { error?: { message?: string }; message?: string };
        message = parsed.error?.message || parsed.message || message;
      } catch {
        // non-JSON upload response
      }
      reject(new Error(message));
    };

    xhr.onerror = () => {
      reject(new Error('Network error while uploading APK binary.'));
    };

    if (isMemoryProxy) {
      xhr.send(params.file);
    } else {
      const formData = new FormData();
      formData.append('cacheControl', '3600');
      formData.append('', params.file);
      xhr.send(formData);
    }
  });
}

type PublishablePlatform = 'android' | 'windows' | 'linux' | 'macos';

interface GitHubPlatformAsset {
  platform: PublishablePlatform;
  url: string;
  fileName: string;
  fileSizeBytes: number | null;
}

export function PublishReleasePanel({
  signingPolicy,
  currentStable,
  currentByPlatform,
  initialPlatform = 'android',
  onCreated,
  onSigningPolicyUpdated,
}: {
  signingPolicy: ReleaseSigningPolicyDto | null;
  currentStable?: AppReleaseDto | null;
  currentByPlatform?: Partial<Record<AppReleasePlatform, AppReleaseDto | null>>;
  initialPlatform?: PublishablePlatform;
  onCreated: (result: { release: AppReleaseDto; notifiedUsersCount: number }) => void;
  onSigningPolicyUpdated?: (updated: ReleaseSigningPolicyDto) => void;
}) {
  const [platform, setPlatform] = useState<PublishablePlatform>(initialPlatform);
  const [channel, setChannel] = useState<AppReleaseChannel>('stable');
  const [sourceMode, setSourceMode] = useState<'github' | 'upload'>('github');
  const [githubUrl, setGithubUrl] = useState<string>('');
  const [inspectingUrl, setInspectingUrl] = useState<boolean>(false);
  const [selectedFile, setSelectedFile] = useState<File | null>(null);
  const [storagePath, setStoragePath] = useState<string | null>(null);
  const [uploadProgress, setUploadProgress] = useState<number>(0);
  const [uploading, setUploading] = useState(false);

  const [inspection, setInspection] = useState<InspectApiResponse | null>(null);
  const [minSupportedBuild, setMinSupportedBuild] = useState<string>('1');
  const [releaseNotes, setReleaseNotes] = useState<string>('');
  const [isMandatory, setIsMandatory] = useState<boolean>(false);
  const [notifyUsers, setNotifyUsers] = useState<boolean>(true);
  const [allowInitialSigningPin, setAllowInitialSigningPin] = useState<boolean>(false);
  const [publishImmediately, setPublishImmediately] = useState<boolean>(true);

  const [reviewConfirmed, setReviewConfirmed] = useState<boolean>(false);
  const [submitting, setSubmitting] = useState<boolean>(false);
  const [updatingPin, setUpdatingPin] = useState<boolean>(false);
  const [error, setError] = useState<string | null>(null);

  const [githubLatest, setGithubLatest] = useState<{
    available: boolean;
    tagName?: string;
    versionName?: string;
    apkUrl?: string;
    fileName?: string;
    fileSizeBytes?: number | null;
    publishedAt?: string | null;
    releaseNotes?: string;
    assetsByPlatform?: Partial<Record<PublishablePlatform, GitHubPlatformAsset>>;
  } | null>(null);
  const [rawGithubLatest, setRawGithubLatest] = useState<{
    available: boolean;
    tagName?: string;
    versionName?: string;
    apkUrl?: string;
    fileName?: string;
    fileSizeBytes?: number | null;
    publishedAt?: string | null;
    releaseNotes?: string;
    assetsByPlatform?: Partial<Record<PublishablePlatform, GitHubPlatformAsset>>;
  } | null>(null);
  const { showToast } = useSakugaToast();

  useEffect(() => {
    async function loadAutoDetectedReleases() {
      try {
        const res = await fetch('/api/admin/releases/github-latest', { credentials: 'include' });
        const ghData = res.ok ? await res.json() : null;
        setRawGithubLatest(ghData?.available ? ghData : null);
      } catch {
        setRawGithubLatest(null);
      }
    }
    void loadAutoDetectedReleases();
  }, []);

  const activePlatformCurrent = currentByPlatform?.[platform] ?? (platform === 'android' ? currentStable : null);

  useEffect(() => {
    if (!rawGithubLatest?.available) {
      setGithubLatest(null);
      return;
    }
    const platAsset =
      rawGithubLatest.assetsByPlatform?.[platform] ??
      (platform === 'android' && rawGithubLatest.apkUrl
        ? {
            platform: 'android' as const,
            url: rawGithubLatest.apkUrl,
            fileName: rawGithubLatest.fileName || 'skavia-latest.apk',
            fileSizeBytes: rawGithubLatest.fileSizeBytes ?? null,
          }
        : null);

    if (!platAsset?.url) {
      setGithubLatest(null);
      return;
    }

    const isNewer =
      !activePlatformCurrent ||
      compareSemver(rawGithubLatest.versionName, activePlatformCurrent.version_name) > 0;

    setGithubLatest({
      ...rawGithubLatest,
      apkUrl: platAsset.url,
      fileName: platAsset.fileName,
      fileSizeBytes: platAsset.fileSizeBytes,
    });

    if (isNewer) {
      setGithubUrl(platAsset.url);
      if (rawGithubLatest.releaseNotes && !releaseNotes.trim()) {
        setReleaseNotes(rawGithubLatest.releaseNotes);
      }
    }
  }, [platform, rawGithubLatest, activePlatformCurrent, releaseNotes]);

  async function handleInspectFromUrl(overrideUrl?: string | unknown) {
    const rawUrl = typeof overrideUrl === 'string' ? overrideUrl : githubUrl;
    const trimmed = rawUrl.trim();
    if (!trimmed) {
      setError('Enter a valid GitHub Release APK download URL.');
      return;
    }
    if (!trimmed.startsWith('http://') && !trimmed.startsWith('https://')) {
      setError('Release URL must start with https://');
      return;
    }

    setError(null);
    setInspection(null);
    setStoragePath(null);
    setReviewConfirmed(false);
    setAllowInitialSigningPin(false);
    setInspectingUrl(true);

    try {
      const inspectRes = await apiFetch<InspectApiResponse>('/api/admin/releases/inspect', {
        method: 'POST',
        body: JSON.stringify({
          platform,
          storagePath: trimmed,
          channel,
        }),
      });

      setStoragePath(trimmed);
      setInspection(inspectRes);
      setMinSupportedBuild(String(Math.min(1, inspectRes.inspected.buildNumber)));
      showToast(`${platform.toUpperCase()} package verified cleanly from Release CDN / URL!`, 'success');
    } catch (err) {
      if (err instanceof AdminApiError && err.code === 'STEP_UP_REQUIRED') {
        setError('Step-Up verification opened. Complete verification, then re-inspect.');
      } else if (err instanceof Error) {
        setError(err.message);
      } else {
        setError('Failed inspecting APK from Release URL.');
      }
    } finally {
      setInspectingUrl(false);
    }
  }

  async function handleFileSelectAndUpload(file: File | null) {
    setError(null);
    setInspection(null);
    setStoragePath(null);
    setUploadProgress(0);
    setReviewConfirmed(false);
    setAllowInitialSigningPin(false);
    setSelectedFile(file);
    if (!file) return;

    const lowerName = file.name.toLowerCase();
    const validExt =
      platform === 'android'
        ? lowerName.endsWith('.apk')
        : /\.(zip|tar\.gz|tgz|appimage|exe|dmg)$/i.test(lowerName);
    if (!validExt) {
      setError(
        platform === 'android'
          ? 'Only signed Android .apk packages are accepted for Android.'
          : `Upload a valid ${platform} distribution package (.zip, .tar.gz, .AppImage, .exe, or .dmg).`
      );
      return;
    }

    setUploading(true);
    try {
      const res = await apiFetch<{
        uploadSession?: {
          storagePath: string;
          signedUploadUrl: string;
          token: string;
          bucket: string;
        };
        storagePath?: string;
        signedUploadUrl?: string;
        token?: string;
        bucket?: string;
      }>('/api/admin/releases/upload-session', {
        method: 'POST',
        body: JSON.stringify({
          platform,
          fileName: file.name,
          fileSizeBytes: file.size,
          channel,
        }),
      });

      const uploadSession = res.uploadSession ?? {
        storagePath: res.storagePath ?? '',
        signedUploadUrl: res.signedUploadUrl ?? '',
        token: res.token ?? '',
        bucket: res.bucket ?? 'app-releases',
      };

      if (!uploadSession.storagePath || !uploadSession.signedUploadUrl) {
        throw new Error('Upload session did not return a valid signed URL.');
      }

      await uploadFileWithProgress({
        file,
        storagePath: uploadSession.storagePath,
        signedUploadUrl: uploadSession.signedUploadUrl,
        onProgress: setUploadProgress,
      });

      const inspectRes = await apiFetch<InspectApiResponse>('/api/admin/releases/inspect', {
        method: 'POST',
        body: JSON.stringify({
          platform,
          storagePath: uploadSession.storagePath,
          channel,
          fileName: file.name,
        }),
      });

      setStoragePath(uploadSession.storagePath);
      setInspection(inspectRes);
      setMinSupportedBuild(String(Math.min(1, inspectRes.inspected.buildNumber)));
    } catch (err) {
      if (err instanceof AdminApiError && err.code === 'STEP_UP_REQUIRED') {
        setError('Step-Up verification opened. Complete verification, then re-select the APK.');
      } else if (err instanceof Error) {
        setError(err.message);
      } else {
        setError('Failed uploading and inspecting APK package.');
      }
    } finally {
      setUploading(false);
    }
  }

  async function handleSubmitRelease(e: React.FormEvent) {
    e.preventDefault();
    if (!inspection || !storagePath) return;

    setError(null);
    const minBuildInt = Number.parseInt(minSupportedBuild, 10);
    if (!Number.isFinite(minBuildInt) || minBuildInt < 1 || minBuildInt > inspection.inspected.buildNumber) {
      setError(`Minimum supported build must be between 1 and ${inspection.inspected.buildNumber}.`);
      return;
    }

    if (inspection.compatibility.requiresInitialPinConfirmation && !allowInitialSigningPin) {
      setError('Confirm pinning the APK signing certificate before saving or publishing.');
      return;
    }

    const derivedFileName =
      selectedFile?.name || storagePath.split('/').pop()?.split('?')[0] || 'skavia-release.apk';

    setSubmitting(true);
    try {
      const result = await apiFetch<{ release: AppReleaseDto; notifiedUsersCount?: number }>(
        '/api/admin/releases',
        {
          method: 'POST',
          body: JSON.stringify({
            platform,
            arch: inspection.inspected.arch ?? undefined,
            installerType: inspection.inspected.installerType ?? undefined,
            channel,
            versionName: inspection.inspected.versionName,
            buildNumber: inspection.inspected.buildNumber,
            minSupportedBuild: minBuildInt,
            releaseNotes: releaseNotes.trim(),
            isMandatory,
            notifyUsers,
            publishImmediately,
            storagePath,
            fileName: derivedFileName,
            allowInitialSigningPin,
          }),
        }
      );

      setSelectedFile(null);
      setStoragePath(null);
      setInspection(null);
      setReleaseNotes('');
      setReviewConfirmed(false);
      setAllowInitialSigningPin(false);
      if (typeof window !== 'undefined') {
        sakugaCelebrate(window.innerWidth / 2 + window.scrollX, window.innerHeight / 2 + window.scrollY, { r: 48 });
      }
      showToast(
        publishImmediately
          ? `Release v${result.release.version_name} published cleanly.`
          : `Validated draft v${result.release.version_name} saved.`,
        'success',
      );
      onCreated({
        release: result.release,
        notifiedUsersCount: result.notifiedUsersCount ?? 0,
      });
    } catch (err) {
      if (err instanceof AdminApiError && err.code === 'STEP_UP_REQUIRED') {
        setError('Step-Up verification is required. Complete verification in the modal and submit again.');
      } else if (err instanceof Error) {
        setError(err.message);
      } else {
        setError('Failed creating release record.');
      }
    } finally {
      setSubmitting(false);
    }
  }

  async function handleRotateSigningPinToUploadedApk() {
    if (!inspection?.inspected.signingCertSha256 || !storagePath) return;
    setError(null);
    setUpdatingPin(true);
    try {
      const targetCert = inspection.inspected.signingCertSha256.trim().toLowerCase();
      const updatedPolicyRes = await apiFetch<{ signingPolicy: ReleaseSigningPolicyDto }>(
        '/api/admin/releases/signing-policy',
        {
          method: 'POST',
          body: JSON.stringify({
            expectedPackageName:
              inspection.signingPolicy.expectedPackageName || inspection.inspected.packageName,
            pinnedSigningCertSha256: targetCert,
            notes: `Rotated signing pin inline while publishing v${inspection.inspected.versionName} (#${inspection.inspected.buildNumber}).`,
            confirmed: true,
          }),
        }
      );

      const reInspected = await apiFetch<InspectApiResponse>('/api/admin/releases/inspect', {
        method: 'POST',
        body: JSON.stringify({
          storagePath,
          channel,
        }),
      });

      setInspection(reInspected);
      onSigningPolicyUpdated?.(updatedPolicyRes.signingPolicy);
      showToast('Signing certificate pin updated & APK re-verified.', 'success');
    } catch (err) {
      if (err instanceof AdminApiError && err.code === 'STEP_UP_REQUIRED') {
        setError('Step-Up verification opened. Complete verification, then click Update Signing Pin again.');
      } else if (err instanceof Error) {
        setError(err.message);
      } else {
        setError('Failed updating signing certificate pin.');
      }
    } finally {
      setUpdatingPin(false);
    }
  }

  const uploadedCertSha256 = inspection?.inspected.signingCertSha256?.toLowerCase() ?? null;
  const activePinnedCertSha256 =
    inspection?.signingPolicy.pinnedSigningCertSha256?.toLowerCase() ??
    signingPolicy?.pinnedSigningCertSha256?.toLowerCase() ??
    null;
  const hasCertMismatch = Boolean(
    uploadedCertSha256 && activePinnedCertSha256 && uploadedCertSha256 !== activePinnedCertSha256
  );
  const hasBlockers = (inspection?.compatibility.blockers.length ?? 0) > 0;
  const canSubmit =
    Boolean(inspection && storagePath) &&
    !hasBlockers &&
    releaseNotes.trim().length >= 10 &&
    reviewConfirmed &&
    (!inspection?.compatibility.requiresInitialPinConfirmation || allowInitialSigningPin);

  return (
    <form onSubmit={handleSubmitRelease} className="space-y-6">
      <div
        className="rounded-xl border p-5 space-y-4"
        style={{ backgroundColor: 'var(--bg-surface)', borderColor: 'var(--border-subtle)' }}
      >
        <div className="flex flex-wrap items-center justify-between gap-3">
          <div>
            <h2 className="text-base font-semibold">1. Select Target Platform &amp; Verify Package</h2>
            <p className="text-xs mt-0.5" style={{ color: 'var(--text-muted)' }}>
              Android APKs run full manifest + X.509 signing checks; Windows, Linux &amp; macOS bundles run container signature + SHA-256 verification.
            </p>
          </div>
          <div className="flex items-center gap-2">
            <label className="text-xs font-semibold uppercase tracking-wider" htmlFor="release-channel">
              Channel
            </label>
            <select
              id="release-channel"
              value={channel}
              disabled={uploading || submitting}
              onChange={(e) => {
                setChannel(e.target.value as AppReleaseChannel);
                setInspection(null);
                setStoragePath(null);
              }}
              className="rounded-lg border px-3 py-1.5 text-xs font-medium"
              style={{ backgroundColor: 'var(--bg-canvas)', borderColor: 'var(--border-subtle)' }}
            >
              <option value="stable">stable (Public & In-App)</option>
              <option value="beta">beta (Opt-In Testers)</option>
              <option value="internal">internal (Staging QA)</option>
            </select>
          </div>
        </div>

        {/* Target Platform Selector */}
        <div className="flex flex-wrap items-center gap-2">
          {(
            [
              ['android', 'Android (.apk)'],
              ['windows', 'Windows Desktop (.zip)'],
              ['linux', 'Linux Desktop (.tar.gz)'],
              ['macos', 'macOS Universal (.zip)'],
            ] as const
          ).map(([platKey, platLabel]) => (
            <button
              key={platKey}
              type="button"
              disabled={uploading || inspectingUrl || submitting}
              onClick={() => {
                setPlatform(platKey);
                setInspection(null);
                setStoragePath(null);
                setGithubUrl('');
                setError(null);
              }}
              className={`px-3 py-1.5 rounded-lg text-xs font-semibold border transition ${
                platform === platKey
                  ? 'bg-blue-700 text-white border-blue-700 shadow-xs'
                  : 'border-slate-300 dark:border-slate-700 hover:bg-slate-100 dark:hover:bg-slate-800'
              }`}
            >
              {platLabel}
            </button>
          ))}
        </div>

        {/* Release Source Mode Selector */}
        <div className="flex items-center gap-2 border-b pb-3" style={{ borderColor: 'var(--border-subtle)' }}>
          <button
            type="button"
            onClick={() => {
              setSourceMode('github');
              setError(null);
            }}
            className={`flex items-center gap-1.5 px-3 py-1.5 rounded-lg text-xs font-semibold transition ${
              sourceMode === 'github'
                ? 'bg-[var(--brand-primary)] text-[var(--on-brand-primary)] shadow-xs'
                : 'text-slate-600 dark:text-slate-400 hover:bg-slate-100 dark:hover:bg-slate-800'
            }`}
          >
            <Globe className="h-3.5 w-3.5" />
            <span>Platform CDN / Release URL</span>
          </button>

          <button
            type="button"
            onClick={() => {
              setSourceMode('upload');
              setError(null);
            }}
            className={`flex items-center gap-1.5 px-3 py-1.5 rounded-lg text-xs font-semibold transition ${
              sourceMode === 'upload'
                ? 'bg-[var(--brand-primary)] text-[var(--on-brand-primary)] shadow-xs'
                : 'text-slate-600 dark:text-slate-400 hover:bg-slate-100 dark:hover:bg-slate-800'
            }`}
          >
            <UploadCloud className="h-3.5 w-3.5" />
            <span>Upload Local File</span>
          </button>
        </div>

        {sourceMode === 'github' ? (
          <div
            className="rounded-xl border p-5 space-y-4"
            style={{ backgroundColor: 'var(--bg-canvas)', borderColor: 'var(--border-subtle)' }}
          >
            {!githubLatest && currentStable && (
              <div
                className="rounded-xl border p-4 flex flex-wrap items-center justify-between gap-3"
                style={{
                  backgroundColor: 'rgba(16, 185, 129, 0.06)',
                  borderColor: 'rgba(16, 185, 129, 0.35)',
                }}
              >
                <div className="space-y-0.5">
                  <p className="text-xs font-bold uppercase tracking-wider text-emerald-700 dark:text-emerald-400">
                    Current Live Release Up to Date
                  </p>
                  <p className="text-xs" style={{ color: 'var(--text-secondary)' }}>
                    v{currentStable.version_name} (Build #{currentStable.build_number}) is already live on {currentStable.channel}. Paste a newer APK URL or switch to &ldquo;Upload Local File&rdquo; for your next version.
                  </p>
                </div>
              </div>
            )}
            {githubLatest?.available && githubLatest.apkUrl && (
              <div
                className="rounded-xl border p-4 flex flex-wrap items-center justify-between gap-3 shadow-xs"
                style={{
                  backgroundColor: 'rgba(16, 185, 129, 0.06)',
                  borderColor: 'rgba(16, 185, 129, 0.4)',
                }}
              >
                <div className="space-y-1">
                  <div className="flex items-center gap-2">
                    <span className="flex h-2 w-2 rounded-full bg-emerald-500 animate-pulse" />
                    <span className="text-[11px] font-bold uppercase tracking-wider text-emerald-700 dark:text-emerald-400">
                      Auto-Detected GitHub Release Build
                    </span>
                  </div>
                  <p className="text-sm font-semibold">
                    {githubLatest.tagName || `v${githubLatest.versionName}`}
                    {typeof githubLatest.fileSizeBytes === 'number'
                      ? ` · ${formatBytes(githubLatest.fileSizeBytes)}`
                      : ''}
                  </p>
                  <p className="text-[11px] font-mono text-slate-500 dark:text-slate-400 break-all">
                    {githubLatest.apkUrl}
                  </p>
                </div>

                <SakugaButton
                  type="button"
                  variant="primary"
                  onClick={() => {
                    const target = githubLatest.apkUrl!;
                    setGithubUrl(target);
                    if (githubLatest.releaseNotes && !releaseNotes.trim()) {
                      setReleaseNotes(githubLatest.releaseNotes);
                    }
                    void handleInspectFromUrl(target);
                    setReviewConfirmed(true);
                  }}
                  disabled={inspectingUrl || submitting}
                  className="px-4 py-2 text-xs font-semibold"
                >
                  <Sparkles className="h-4 w-4" />
                  <span>{inspectingUrl ? 'Verifying Package…' : '⚡ 1-Click Load & Auto-Verify'}</span>
                </SakugaButton>
              </div>
            )}


            <div className="space-y-1">
              <label htmlFor="github-apk-url" className="text-xs font-semibold uppercase tracking-wider block">
                Direct GitHub Release / CDN APK Download URL
              </label>
              <p className="text-xs" style={{ color: 'var(--text-muted)' }}>
                Paste any external release APK URL, or use the 1-Click Load button above for your deployed CDN build.
              </p>
            </div>

            <div className="flex flex-col sm:flex-row items-stretch sm:items-center gap-2">
              <div className="relative flex-1">
                <LinkIcon className="absolute left-3 top-2.5 h-4 w-4 text-slate-400" />
                <input
                  id="github-apk-url"
                  type="url"
                  value={githubUrl}
                  disabled={inspectingUrl || submitting}
                  onChange={(e) => setGithubUrl(e.target.value)}
                  placeholder="https://github.com/Ti838/SKAVIA/releases/download/v1.0.0/skavia-latest.apk"
                  className="w-full pl-9 pr-3 py-2 text-xs font-mono rounded-lg border outline-none focus:border-blue-500"
                  style={{ backgroundColor: 'var(--bg-surface)', borderColor: 'var(--border-subtle)' }}
                />
              </div>

              <SakugaButton
                type="button"
                variant="primary"
                onClick={() => void handleInspectFromUrl()}
                disabled={inspectingUrl || submitting || !githubUrl.trim()}
                className="px-4 py-2 text-xs font-semibold shrink-0"
              >
                {inspectingUrl ? 'Fetching & Verifying...' : 'Inspect & Verify Package'}
              </SakugaButton>
            </div>

            <p className="text-[11px]" style={{ color: 'var(--text-muted)' }}>
              Expected package: <span className="font-mono-code">{signingPolicy?.expectedPackageName ?? 'com.example.skavia'}</span>
              {signingPolicy?.pinnedSigningCertSha256
                ? ` · Pinned Cert: ${shortFingerprint(signingPolicy.pinnedSigningCertSha256)}`
                : ' · Signing pin will lock on first release'}
            </p>
          </div>
        ) : (
          <label
            className="flex flex-col items-center justify-center rounded-xl border-2 border-dashed p-6 cursor-pointer transition hover:border-blue-500"
            style={{ backgroundColor: 'var(--bg-canvas)', borderColor: 'var(--border-subtle)' }}
          >
            <UploadCloud className="h-8 w-8 text-blue-600 mb-2" />
            <p className="text-sm font-semibold">
              {selectedFile ? selectedFile.name : platform === 'android' ? 'Choose a signed SKAVIA .apk file to upload' : `Choose a SKAVIA ${platform} installer or archive (.exe, .deb, .zip, .tar.gz, .AppImage, .dmg)`}
            </p>
            <p className="text-xs mt-1" style={{ color: 'var(--text-muted)' }}>
              Expected package: <span className="font-mono-code">{signingPolicy?.expectedPackageName ?? 'com.example.skavia'}</span>
              {signingPolicy?.pinnedSigningCertSha256
                ? ` · Pinned Cert: ${shortFingerprint(signingPolicy.pinnedSigningCertSha256)}`
                : ' · Signing pin will lock on first release'}
            </p>
            <input
              type="file"
              accept={platform === 'android' ? '.apk,application/vnd.android.package-archive' : '.exe,.msi,.deb,.AppImage,.zip,.tar.gz,.tgz,.dmg,.ipa'}
              className="hidden"
              disabled={uploading || submitting}
              onChange={(e) => void handleFileSelectAndUpload(e.target.files?.[0] ?? null)}
            />
          </label>
        )}

        {uploading && (
          <SakugaProgress
            value={uploadProgress}
            label="Uploading to private release staging & running cryptographic inspection…"
          />
        )}

        {error && (
          <div className="rounded-lg border border-red-300 dark:border-red-800/70 bg-red-50 dark:bg-red-950/40 px-4 py-3 text-xs text-red-800 dark:text-red-200">
            {error}
          </div>
        )}
      </div>

      {inspection && (
        <div
          className="rounded-xl border p-5 space-y-4"
          style={{ backgroundColor: 'var(--bg-surface)', borderColor: 'var(--border-subtle)' }}
        >
          <div className="flex items-center justify-between gap-3">
            <div className="flex items-center gap-2">
              {hasBlockers ? (
                <ShieldAlert className="h-5 w-5 text-red-600" />
              ) : (
                <FileCheck2 className="h-5 w-5 text-emerald-600" />
              )}
              <h2 className="text-base font-semibold">2. Server-Verified Package Identity &amp; Metadata</h2>
            </div>
            <span
              className={`rounded-full px-2.5 py-0.5 text-xs font-semibold ${
                hasBlockers
                  ? 'bg-red-100 text-red-800 dark:bg-red-950/60 dark:text-red-200'
                  : 'bg-emerald-100 text-emerald-800 dark:bg-emerald-950/60 dark:text-emerald-200'
              }`}
            >
              {hasBlockers ? 'Verification Blocked' : 'Cryptographically Verified'}
            </span>
          </div>

          <div className="grid grid-cols-2 sm:grid-cols-4 gap-3 text-xs">
            <div className="rounded-lg border p-3" style={{ borderColor: 'var(--border-subtle)' }}>
              <p style={{ color: 'var(--text-muted)' }}>Package ID</p>
              <p className="font-mono-code font-semibold mt-0.5 truncate">{inspection.inspected.packageName}</p>
            </div>
            <div className="rounded-lg border p-3" style={{ borderColor: 'var(--border-subtle)' }}>
              <p style={{ color: 'var(--text-muted)' }}>Version & Build</p>
              <p className="font-semibold mt-0.5">
                v{inspection.inspected.versionName} (build #{inspection.inspected.buildNumber})
              </p>
            </div>
            <div className="rounded-lg border p-3" style={{ borderColor: 'var(--border-subtle)' }}>
              <p style={{ color: 'var(--text-muted)' }}>
                {platform === 'android' ? 'Android SDK' : 'Target Arch & Format'}
              </p>
              <p className="font-semibold mt-0.5">
                {platform === 'android'
                  ? `minSdk ${inspection.inspected.minSdkVersion ?? '—'} · targetSdk ${inspection.inspected.targetSdkVersion ?? '—'}`
                  : `${inspection.inspected.arch ?? 'x64'} · ${inspection.inspected.installerType ?? 'archive'}`}
              </p>
            </div>
            <div className="rounded-lg border p-3" style={{ borderColor: 'var(--border-subtle)' }}>
              <p style={{ color: 'var(--text-muted)' }}>Binary Size</p>
              <p className="font-semibold mt-0.5">{formatBytes(inspection.inspected.fileSizeBytes)}</p>
            </div>
          </div>

          <div className="grid grid-cols-1 lg:grid-cols-2 gap-3 text-xs">
            <div className="rounded-lg border p-3" style={{ borderColor: 'var(--border-subtle)' }}>
              <p style={{ color: 'var(--text-muted)' }}>APK File SHA-256</p>
              <p className="font-mono-code break-all mt-0.5">{inspection.inspected.sha256Checksum}</p>
            </div>
            <div className="rounded-lg border p-3" style={{ borderColor: 'var(--border-subtle)' }}>
              <p style={{ color: 'var(--text-muted)' }}>
                {platform === 'android'
                  ? `Signing Certificate SHA-256 (${inspection.inspected.signingSchemes.join(', ') || 'None'})`
                  : 'Verification Method'}
              </p>
              <p className="font-mono-code break-all mt-0.5">
                {platform === 'android'
                  ? inspection.inspected.signingCertSha256 ?? 'Missing verified X.509 certificate'
                  : 'Container signature + SHA-256 integrity hash verified'}
              </p>
            </div>
          </div>

          {inspection.compatibility.blockers.map((blocker) => (
            <div
              key={blocker}
              className="rounded-lg border border-red-300 dark:border-red-800/70 bg-red-50 dark:bg-red-950/40 px-3.5 py-2.5 text-xs text-red-800 dark:text-red-200 flex items-start gap-2"
            >
              <ShieldAlert className="h-4 w-4 shrink-0 mt-0.5" />
              <span>{blocker}</span>
            </div>
          ))}

          {hasCertMismatch && (
            <div className="rounded-lg border border-amber-300 dark:border-amber-700/70 bg-amber-50/80 dark:bg-amber-950/40 p-3.5 text-xs text-amber-950 dark:text-amber-100 space-y-2.5">
              <div className="flex items-start gap-2">
                <KeyRound className="h-4 w-4 shrink-0 mt-0.5 text-amber-700 dark:text-amber-300" />
                <div className="space-y-1">
                  <p className="font-semibold">
                    Signed with a different keystore? (Team Keystore Rotation)
                  </p>
                  <p className="opacity-90">
                    If you intentionally switched to the shared SKAVIA team keystore (
                    <span className="font-mono-code">skavia-release.jks</span>) or rotated keys, you can update the trusted signing pin directly to this APK&apos;s certificate and re-verify without re-uploading. Note: Android devices running a build signed by the old key will need a one-time reinstall; after switching to one shared team keystore, all teammates&apos; builds will upgrade seamlessly in-place.
                  </p>
                </div>
              </div>
              <div className="flex justify-end">
                <SakugaButton
                  type="button"
                  variant="secondary"
                  intensity="subtle"
                  disabled={updatingPin || uploading || submitting}
                  onClick={() => void handleRotateSigningPinToUploadedApk()}
                  className="px-3.5 py-2 text-xs"
                >
                  <KeyRound className="h-3.5 w-3.5" />
                  <span>
                    {updatingPin ? 'Updating Signing Pin…' : 'Update Signing Pin to This APK & Re-Verify'}
                  </span>
                </SakugaButton>
              </div>
            </div>
          )}

          {inspection.compatibility.warnings.map((warning) => (
            <div
              key={warning}
              className="rounded-lg border border-amber-300 dark:border-amber-800/70 bg-amber-50 dark:bg-amber-950/40 px-3.5 py-2.5 text-xs text-amber-800 dark:text-amber-200 flex items-start gap-2"
            >
              <AlertTriangle className="h-4 w-4 shrink-0 mt-0.5" />
              <span>{warning}</span>
            </div>
          ))}

          {inspection.compatibility.requiresInitialPinConfirmation && !hasBlockers && (
            <label className="flex items-start gap-2.5 rounded-lg border border-amber-300 dark:border-amber-700/60 bg-amber-50/70 dark:bg-amber-950/30 p-3 text-xs cursor-pointer">
              <input
                type="checkbox"
                checked={allowInitialSigningPin}
                onChange={(e) => setAllowInitialSigningPin(e.target.checked)}
                className="mt-0.5"
              />
              <span>
                <strong className="inline-flex items-center gap-1">
                  <Lock className="h-3.5 w-3.5" /> Lock Initial Certificate Pin:
                </strong>{' '}
                Confirm this APK was signed with the official SKAVIA keystore. Future releases will be rejected if signed by a different certificate.
              </span>
            </label>
          )}
        </div>
      )}

      {inspection && !hasBlockers && (
        <div
          className="rounded-xl border p-5 space-y-4"
          style={{ backgroundColor: 'var(--bg-surface)', borderColor: 'var(--border-subtle)' }}
        >
          <h2 className="text-base font-semibold">3. Release Policy, Changelog & Publication</h2>

          <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
            <div>
              <label className="block text-xs font-semibold uppercase tracking-wider mb-1">
                Minimum Supported Build
              </label>
              <input
                type="number"
                min={1}
                max={inspection.inspected.buildNumber}
                value={minSupportedBuild}
                onChange={(e) => setMinSupportedBuild(e.target.value)}
                required
                className="w-full rounded-lg border px-3 py-2 text-sm outline-none focus:ring-2 focus:ring-blue-500"
                style={{ backgroundColor: 'var(--bg-canvas)', borderColor: 'var(--border-subtle)' }}
              />
              <p className="text-[11px] mt-1" style={{ color: 'var(--text-muted)' }}>
                Devices installed below build #{minSupportedBuild || '1'} will be required to upgrade immediately.
              </p>
            </div>

            <div className="space-y-2.5 pt-1">
              <label className="flex items-start gap-2.5 text-xs cursor-pointer">
                <input
                  type="checkbox"
                  checked={isMandatory}
                  onChange={(e) => setIsMandatory(e.target.checked)}
                  className="mt-0.5"
                />
                <span>
                  <strong>Mandatory Update</strong> — Remove &quot;Later&quot; dismissal in the Android app and require upgrade to this build.
                </span>
              </label>

              <label className="flex items-start gap-2.5 text-xs cursor-pointer">
                <input
                  type="checkbox"
                  checked={notifyUsers}
                  onChange={(e) => setNotifyUsers(e.target.checked)}
                  className="mt-0.5"
                />
                <span>
                  <strong>Broadcast In-App Notification</strong> — Deliver update notifications into users&apos; SKAVIA Notification Center on publish.
                </span>
              </label>

              <label className="flex items-start gap-2.5 text-xs cursor-pointer">
                <input
                  type="checkbox"
                  checked={publishImmediately}
                  onChange={(e) => setPublishImmediately(e.target.checked)}
                  className="mt-0.5"
                />
                <span>
                  <strong>Publish Immediately</strong> — Uncheck to save as a validated draft for staged rollout review first.
                </span>
              </label>
            </div>
          </div>

          <div>
            <label className="block text-xs font-semibold uppercase tracking-wider mb-1">
              Release Notes (shown in app update modal &amp; public SKAVIA website)
            </label>
            <textarea
              rows={4}
              required
              minLength={10}
              value={releaseNotes}
              onChange={(e) => setReleaseNotes(e.target.value)}
              placeholder="- Improved worker dispatch stability&#10;- Added biometric session verification&#10;- Critical security and performance fixes"
              className="w-full rounded-lg border p-3 text-sm outline-none focus:ring-2 focus:ring-blue-500"
              style={{ backgroundColor: 'var(--bg-canvas)', borderColor: 'var(--border-subtle)' }}
            />
          </div>

          <label className="flex items-start gap-2.5 rounded-lg border p-3 text-xs cursor-pointer" style={{ borderColor: 'var(--border-subtle)' }}>
            <input
              type="checkbox"
              checked={reviewConfirmed}
              onChange={(e) => setReviewConfirmed(e.target.checked)}
              className="mt-0.5"
            />
            <span>
              I have reviewed the version (<strong>v{inspection.inspected.versionName}</strong>, build{' '}
              <strong>#{inspection.inspected.buildNumber}</strong>), target channel (<strong>{channel}</strong>), and SHA-256 checksum before committing this release.
            </span>
          </label>

          <div className="flex justify-end gap-3">
            <SakugaButton
              type="submit"
              variant="primary"
              intensity="medium"
              disabled={!canSubmit || submitting}
              className="px-5 py-2.5"
            >
              <CheckCircle2 className="h-4 w-4" />
              <span>
                {submitting
                  ? 'Processing Release…'
                  : publishImmediately
                    ? `Publish v${inspection.inspected.versionName} (${channel})`
                    : 'Save Validated Draft'}
              </span>
            </SakugaButton>
          </div>
        </div>
      )}
    </form>
  );
}

