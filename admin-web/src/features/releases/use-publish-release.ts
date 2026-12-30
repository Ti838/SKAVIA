'use client';

import { useEffect, useState } from 'react';
import type { AppReleaseChannel, AppReleasePlatform } from '@/lib/contracts';
import { AdminApiError, apiFetch } from '@/lib/api-client';
import { compareSemver } from '@/lib/formatters';
import { useSakugaToast } from '@/components/sakuga';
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

export type PublishablePlatform = 'android' | 'windows' | 'linux' | 'macos';

interface GitHubPlatformAsset {
  platform: PublishablePlatform;
  url: string;
  fileName: string;
  fileSizeBytes: number | null;
}

/** What PublishReleasePanel knows and does; the screen itself only lays it out. */
export function usePublishRelease({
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

  const [missingAndroidTag, setMissingAndroidTag] = useState<string | null>(null);

  const { showToast } = useSakugaToast();

  useEffect(() => {
    async function loadAutoDetectedReleases() {
      try {
        const res = await fetch('/api/admin/releases/github-latest', { credentials: 'include' });
        const ghData = res.ok ? await res.json() : null;
        setRawGithubLatest(ghData?.available ? ghData : null);
        setMissingAndroidTag(ghData?.missingAndroidTag ?? null);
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

  return {
    platform,
    setPlatform,
    channel,
    setChannel,
    sourceMode,
    setSourceMode,
    githubUrl,
    setGithubUrl,
    inspectingUrl,
    selectedFile,
    setStoragePath,
    uploadProgress,
    uploading,
    inspection,
    setInspection,
    minSupportedBuild,
    setMinSupportedBuild,
    releaseNotes,
    setReleaseNotes,
    isMandatory,
    setIsMandatory,
    notifyUsers,
    setNotifyUsers,
    allowInitialSigningPin,
    setAllowInitialSigningPin,
    publishImmediately,
    setPublishImmediately,
    reviewConfirmed,
    setReviewConfirmed,
    submitting,
    updatingPin,
    error,
    setError,
    githubLatest,
    missingAndroidTag,
    handleInspectFromUrl,
    handleFileSelectAndUpload,
    handleSubmitRelease,
    handleRotateSigningPinToUploadedApk,
    hasCertMismatch,
    hasBlockers,
    canSubmit,
  };
}
