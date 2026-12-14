import type {
  DistributionInfo,
  PlatformReleaseDistribution,
} from '@/features/public-website/data/public-site-data';
import type { AppReleasePlatform } from '@/lib/contracts';
import type { AppReleaseDto } from '@/lib/types';
import { getServerEnvConfig } from '@/server/config/env';
import { getCurrentPublicRelease } from '@/server/releases/public-release-snapshot';

function mapPublishedRelease(
  origin: string,
  platform: AppReleasePlatform,
  release: AppReleaseDto | null,
  fallbackMethod: string,
  defaultArch: string,
  defaultInstaller: string
): PlatformReleaseDistribution {
  if (!release) {
    return {
      platform,
      published: false,
      releaseId: null,
      downloadUrl: null,
      version: null,
      buildNumber: null,
      minSupportedBuild: null,
      minSdkVersion: platform === 'android' ? 24 : null,
      fileName: null,
      fileSizeBytes: null,
      sha256Checksum: null,
      signingCertSha256: null,
      arch: defaultArch,
      installerType: defaultInstaller,
      releaseNotes: null,
      isMandatory: false,
      publishedAt: null,
      channel: 'stable',
      distributionMethod: fallbackMethod,
      signingStatus:
        platform === 'ios' || platform === 'macos' ? 'apple_signing_required' : 'unpublished',
    };
  }

  const rawPath = release.storage_path;
  const isDirectStatic =
    rawPath.startsWith('/downloads/') || rawPath.startsWith('downloads/');

  const downloadPath = isDirectStatic
    ? `/downloads/${release.file_name || 'skavia-latest.apk'}`
    : `${origin}/api/public/releases/${release.release_id}/download`;

  return {
    platform,
    published: true,
    releaseId: release.release_id,
    downloadUrl: downloadPath,
    version: release.version_name,
    buildNumber: release.build_number,
    minSupportedBuild: release.min_supported_build,
    minSdkVersion: release.min_sdk_version,
    fileName: release.file_name,
    fileSizeBytes: release.file_size_bytes,
    sha256Checksum: release.sha256_checksum,
    signingCertSha256: release.signing_cert_sha256,
    arch: release.arch || defaultArch,
    installerType: release.installer_type || defaultInstaller,
    releaseNotes: release.release_notes,
    isMandatory: release.is_mandatory,
    publishedAt: release.published_at,
    channel: release.channel,
    distributionMethod: fallbackMethod,
    signingStatus: release.signing_cert_sha256 ? 'signed' : 'sha256_verified',
  };
}

export async function getPublicDistributionSnapshot(
  origin: string
): Promise<DistributionInfo> {
  const safeGet = async (platform: AppReleasePlatform): Promise<AppReleaseDto | null> => {
    try {
      return await getCurrentPublicRelease(platform, 'stable');
    } catch {
      return null;
    }
  };

  const [androidRelease, windowsRelease, linuxRelease, macosRelease, iosRelease] =
    await Promise.all([
      safeGet('android'),
      safeGet('windows'),
      safeGet('linux'),
      safeGet('macos'),
      safeGet('ios'),
    ]);

  let envCfg: ReturnType<typeof getServerEnvConfig> | null = null;
  try {
    envCfg = getServerEnvConfig();
  } catch {
    envCfg = null;
  }

  const iosUrl =
    envCfg?.iosAppStoreUrl ||
    process.env.NEXT_PUBLIC_IOS_APP_STORE_URL?.trim() ||
    null;

  const configuredApkUrl =
    envCfg?.androidApkUrl ||
    process.env.NEXT_PUBLIC_ANDROID_APK_URL?.trim() ||
    null;
  const configuredVersion =
    envCfg?.androidVersion ||
    process.env.NEXT_PUBLIC_ANDROID_VERSION?.trim() ||
    '1.0.0';

  const androidPlatform = androidRelease
    ? mapPublishedRelease(
        origin,
        'android',
        androidRelease,
        'Official Universal Signed Production APK',
        'universal-arm',
        'apk'
      )
    : configuredApkUrl
      ? {
          platform: 'android' as const,
          published: true,
          releaseId: 'configured-android-apk',
          downloadUrl: configuredApkUrl,
          version: configuredVersion,
          buildNumber: null,
          minSupportedBuild: null,
          minSdkVersion: 24,
          fileName: 'skavia-latest.apk',
          fileSizeBytes: null,
          sha256Checksum: null,
          signingCertSha256: null,
          arch: 'universal-arm',
          installerType: 'apk',
          releaseNotes:
            'A download URL is configured, but its release metadata is not present in the SKAVIA release registry.',
          isMandatory: false,
          publishedAt: new Date().toISOString(),
          channel: 'stable',
          distributionMethod: 'Configured Android URL; metadata not verified',
          signingStatus: 'unpublished' as const,
        }
      : mapPublishedRelease(
          origin,
          'android',
          null,
          'Pending Official Release Publication',
          'universal-arm',
          'apk'
        );

  const windowsPlatform = mapPublishedRelease(
    origin,
    'windows',
    windowsRelease,
    windowsRelease
      ? 'Official SKAVIA Windows x64 Desktop Bundle (SHA-256 Verified)'
      : 'Windows x64 Release Pending Super Admin Publish',
    'x64',
    'zip'
  );

  const linuxPlatform = mapPublishedRelease(
    origin,
    'linux',
    linuxRelease,
    linuxRelease
      ? 'Official SKAVIA Linux x64 GTK3 Bundle (SHA-256 Verified)'
      : 'Linux x64 Release Pending Super Admin Publish',
    'x64',
    'tar.gz'
  );

  const macosPlatform = mapPublishedRelease(
    origin,
    'macos',
    macosRelease,
    macosRelease
      ? 'SKAVIA macOS Universal Application Bundle'
      : 'Requires Apple Developer ID Certificate & Notarization for Public Gatekeeper',
    'universal',
    'zip'
  );

  const iosPlatform: PlatformReleaseDistribution = iosRelease
    ? mapPublishedRelease(
        origin,
        'ios',
        iosRelease,
        'Official App Store / TestFlight Release',
        'arm64',
        'ipa'
      )
    : {
        platform: 'ios',
        published: Boolean(iosUrl),
        releaseId: null,
        downloadUrl: iosUrl,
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
        distributionMethod: iosUrl
          ? 'Configured App Store URL'
          : 'Requires Apple Developer Program Enrollment for TestFlight / App Store',
        signingStatus: iosUrl ? 'signed' : 'apple_signing_required',
      };

  return {
    android: {
      published: androidPlatform.published,
      releaseId: androidPlatform.releaseId,
      apkUrl: androidPlatform.downloadUrl ?? '',
      version: androidPlatform.version,
      buildNumber: androidPlatform.buildNumber,
      minSupportedBuild: androidPlatform.minSupportedBuild,
      minSdkVersion: androidPlatform.minSdkVersion,
      fileName: androidPlatform.fileName ?? '',
      fileSizeBytes: androidPlatform.fileSizeBytes,
      sha256Checksum: androidPlatform.sha256Checksum,
      signingCertSha256: androidPlatform.signingCertSha256,
      releaseNotes: androidPlatform.releaseNotes,
      isMandatory: androidPlatform.isMandatory,
      publishedAt: androidPlatform.publishedAt,
      channel: androidPlatform.channel,
      distributionMethod: androidPlatform.distributionMethod,
    },
    ios: {
      published: iosPlatform.published,
      storeUrl: iosPlatform.downloadUrl,
      distributionMethod: iosPlatform.distributionMethod,
    },
    platforms: {
      android: androidPlatform,
      windows: windowsPlatform,
      linux: linuxPlatform,
      macos: macosPlatform,
      ios: iosPlatform,
    },
  };
}
