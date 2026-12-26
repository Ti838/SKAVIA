import type { AppReleasePlatform } from '@/lib/contracts';

export interface PlatformReleaseDistribution {
  platform: AppReleasePlatform;
  published: boolean;
  releaseId: string | null;
  downloadUrl: string | null;
  version: string | null;
  buildNumber: number | null;
  minSupportedBuild: number | null;
  minSdkVersion: number | null;
  fileName: string | null;
  fileSizeBytes: number | null;
  sha256Checksum: string | null;
  signingCertSha256: string | null;
  arch: string | null;
  installerType: string | null;
  releaseNotes: string | null;
  isMandatory: boolean;
  publishedAt: string | null;
  channel: string | null;
  distributionMethod: string;
  signingStatus: 'signed' | 'sha256_verified' | 'apple_signing_required' | 'unpublished';
}

export interface DistributionInfo {
  android: {
    published: boolean;
    releaseId?: string | null;
    apkUrl: string | null;
    version: string | null;
    buildNumber?: number | null;
    minSupportedBuild?: number | null;
    minSdkVersion?: number | null;
    fileName?: string | null;
    fileSizeBytes?: number | null;
    sha256Checksum?: string | null;
    signingCertSha256?: string | null;
    releaseNotes?: string | null;
    isMandatory?: boolean;
    publishedAt?: string | null;
    channel?: string | null;
    distributionMethod: string;
  };
  ios: {
    published: boolean;
    storeUrl: string | null;
    distributionMethod: string;
  };
  platforms?: Partial<Record<AppReleasePlatform, PlatformReleaseDistribution>>;
}

export const INITIAL_DISTRIBUTION: DistributionInfo = {
  android: {
    published: false,
    releaseId: null,
    apkUrl: null,
    version: null,
    buildNumber: null,
    minSupportedBuild: null,
    minSdkVersion: 24,
    fileName: null,
    fileSizeBytes: null,
    sha256Checksum: null,
    signingCertSha256: null,
    releaseNotes: null,
    isMandatory: false,
    publishedAt: null,
    channel: 'stable',
    distributionMethod: 'Pending Official Release Publication',
  },
  ios: {
    published: false,
    storeUrl: null,
    distributionMethod: 'No App Store URL configured',
  },
  platforms: {
    android: {
      platform: 'android',
      published: false,
      releaseId: null,
      downloadUrl: null,
      version: null,
      buildNumber: null,
      minSupportedBuild: null,
      minSdkVersion: 24,
      fileName: null,
      fileSizeBytes: null,
      sha256Checksum: null,
      signingCertSha256: null,
      arch: 'universal-arm',
      installerType: 'apk',
      releaseNotes: null,
      isMandatory: false,
      publishedAt: null,
      channel: 'stable',
      distributionMethod: 'Pending Official Release Publication',
      signingStatus: 'unpublished',
    },
    windows: {
      platform: 'windows',
      published: false,
      releaseId: null,
      downloadUrl: null,
      version: null,
      buildNumber: null,
      minSupportedBuild: null,
      minSdkVersion: null,
      fileName: null,
      fileSizeBytes: null,
      sha256Checksum: null,
      signingCertSha256: null,
      arch: 'x64',
      installerType: 'zip',
      releaseNotes: null,
      isMandatory: false,
      publishedAt: null,
      channel: 'stable',
      distributionMethod: 'Not available yet',
      signingStatus: 'unpublished',
    },
    linux: {
      platform: 'linux',
      published: false,
      releaseId: null,
      downloadUrl: null,
      version: null,
      buildNumber: null,
      minSupportedBuild: null,
      minSdkVersion: null,
      fileName: null,
      fileSizeBytes: null,
      sha256Checksum: null,
      signingCertSha256: null,
      arch: 'x64',
      installerType: 'tar.gz',
      releaseNotes: null,
      isMandatory: false,
      publishedAt: null,
      channel: 'stable',
      distributionMethod: 'Not available yet',
      signingStatus: 'unpublished',
    },
    macos: {
      platform: 'macos',
      published: false,
      releaseId: null,
      downloadUrl: null,
      version: null,
      buildNumber: null,
      minSupportedBuild: null,
      minSdkVersion: null,
      fileName: null,
      fileSizeBytes: null,
      sha256Checksum: null,
      signingCertSha256: null,
      arch: 'universal',
      installerType: 'zip',
      releaseNotes: null,
      isMandatory: false,
      publishedAt: null,
      channel: 'stable',
      distributionMethod: 'Not available yet',
      signingStatus: 'apple_signing_required',
    },
    ios: {
      platform: 'ios',
      published: false,
      releaseId: null,
      downloadUrl: null,
      version: null,
      buildNumber: null,
      minSupportedBuild: null,
      minSdkVersion: null,
      fileName: null,
      fileSizeBytes: null,
      sha256Checksum: null,
      signingCertSha256: null,
      arch: 'arm64',
      installerType: 'ipa',
      releaseNotes: null,
      isMandatory: false,
      publishedAt: null,
      channel: 'stable',
      distributionMethod: 'Not available yet',
      signingStatus: 'apple_signing_required',
    },
  },
};
