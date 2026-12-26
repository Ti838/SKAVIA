import type { AppReleasePlatform } from '../contracts';

export interface ApkInspectionSummaryDto {
  platform?: AppReleasePlatform;
  arch?: string | null;
  installerType?: string | null;
  inspectionKind?: 'android_apk' | 'desktop_bundle';
  packageName: string;
  versionName: string;
  buildNumber: number;
  minSdkVersion: number | null;
  targetSdkVersion: number | null;
  fileSizeBytes: number;
  sha256Checksum: string;
  signingCertSha256: string | null;
  signingCertSubject: string | null;
  signingSchemes: string[];
  hasAndroidManifest: boolean;
  hasDex: boolean;
}

export interface AppReleaseDto {
  release_id: string;
  platform: AppReleasePlatform;
  arch?: string | null;
  installer_type?: string | null;
  channel: 'stable' | 'beta' | 'internal';
  package_name: string;
  version_name: string;
  build_number: number;
  min_supported_build: number;
  min_sdk_version: number | null;
  target_sdk_version: number | null;
  release_notes: string;
  is_mandatory: boolean;
  status: 'draft' | 'validated' | 'published' | 'suspended' | 'archived';
  is_current: boolean;
  storage_bucket: string;
  storage_path: string;
  file_name: string;
  file_size_bytes: number;
  sha256_checksum: string;
  signing_cert_sha256: string | null;
  signing_schemes: string[];
  notify_users: boolean;
  notifications_dispatched_at: string | null;
  rolled_back_from_release_id: string | null;
  suspension_reason: string | null;
  created_by: string | null;
  validated_by: string | null;
  published_by: string | null;
  validated_at: string | null;
  published_at: string | null;
  suspended_at: string | null;
  archived_at: string | null;
  created_at: string;
  updated_at: string;
}

export interface ReleaseSigningPolicyDto {
  expectedPackageName: string;
  pinnedSigningCertSha256: string | null;
  updatedAt: string | null;
  updatedBy: string | null;
}

export interface AppReleaseAnalyticsDto {
  totalCheckIns: number;
  totalDownloadsStarted: number;
  totalDownloadsCompleted: number;
  totalChecksumVerified: number;
  totalChecksumFailed: number;
  totalInstallerLaunched: number;
  totalInstallFailed: number;
  recentEvents: Array<{
    event_id: string;
    release_id: string | null;
    channel: string;
    installed_build: number | null;
    installed_version: string | null;
    target_build: number | null;
    event_type: string;
    android_api_level: number | null;
    created_at: string;
  }>;
  versionDistribution: Array<{
    installedBuild: number;
    installedVersion: string;
    checkIns: number;
  }>;
}
