import type { DistributionInfo } from '@/features/public-website/public-site-data';
import { getServerEnvConfig } from '@/server/config/env';
import { getAdminRepository } from '@/server/db/store-factory';

export async function getPublicDistributionSnapshot(
  origin: string
): Promise<DistributionInfo> {
  let androidRelease = null;
  try {
    const repo = getAdminRepository();
    androidRelease = await repo.getCurrentPublishedRelease({
      platform: 'android',
      channel: 'stable',
    });
  } catch {
    androidRelease = null;
  }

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

  if (androidRelease) {
    const rawPath = androidRelease.storage_path;
    const isDirectStatic =
      rawPath.startsWith('/downloads/') || rawPath.startsWith('downloads/');

    const downloadPath = isDirectStatic
      ? `/downloads/${androidRelease.file_name || 'skavia-latest.apk'}`
      : `${origin}/api/public/releases/${androidRelease.release_id}/download`;

    return {
      android: {
        published: true,
        releaseId: androidRelease.release_id,
        apkUrl: downloadPath,
        arm64Url: '/downloads/skavia-arm64-v8a.apk',
        arm64SizeBytes: 26941473,
        arm64Sha256Checksum: '0142205dc29c06d723d531f85e137115ddd5f156e6af83ffb22162846d8d5d47',
        armv7Url: '/downloads/skavia-armeabi-v7a.apk',
        armv7SizeBytes: 24956399,
        armv7Sha256Checksum: 'cd3310ee62f06011ff3adaf972a878c2438185c751f8a6a2b770e8c6b7e2652a',
        version: androidRelease.version_name,
        buildNumber: androidRelease.build_number,
        minSupportedBuild: androidRelease.min_supported_build,
        minSdkVersion: androidRelease.min_sdk_version,
        fileName: androidRelease.file_name || 'skavia-latest.apk',
        fileSizeBytes: androidRelease.file_size_bytes,
        sha256Checksum: androidRelease.sha256_checksum,
        signingCertSha256: androidRelease.signing_cert_sha256,
        releaseNotes: androidRelease.release_notes,
        isMandatory: androidRelease.is_mandatory,
        publishedAt: androidRelease.published_at,
        channel: androidRelease.channel,
        distributionMethod: 'Official Universal Signed Production APK',
      },
      ios: {
        published: Boolean(iosUrl),
        storeUrl: iosUrl,
        distributionMethod: iosUrl
          ? 'Official Apple App Store'
          : 'Planned / Pending App Store Release',
      },
    };
  }

  const configuredApkUrl =
    envCfg?.androidApkUrl ||
    process.env.NEXT_PUBLIC_ANDROID_APK_URL?.trim() ||
    null;
  const configuredVersion =
    envCfg?.androidVersion ||
    process.env.NEXT_PUBLIC_ANDROID_VERSION?.trim() ||
    '1.0.0';

  if (configuredApkUrl) {
    return {
      android: {
        published: true,
        releaseId: 'configured-android-apk',
        apkUrl: configuredApkUrl,
        version: configuredVersion,
        buildNumber: 1,
        minSupportedBuild: 1,
        minSdkVersion: 24,
        fileName: 'skavia-latest.apk',
        fileSizeBytes: 47919680,
        sha256Checksum: '91c52f941f59addb12810ddbab181c389b56d6f22deebdb2428baf04053c8b08',
        signingCertSha256: 'a6c6ad658e258775d27e56e280f75c61f707aa8c27de62274e3ebd0a6f0c02c1',
        releaseNotes: 'Configured official Android distribution release.',
        isMandatory: false,
        publishedAt: new Date().toISOString(),
        channel: 'stable',
        distributionMethod: 'Configured Signed Android Distribution URL',
        arm64Url: '/downloads/skavia-arm64-v8a.apk',
        arm64SizeBytes: 26941473,
        arm64Sha256Checksum: '0142205dc29c06d723d531f85e137115ddd5f156e6af83ffb22162846d8d5d47',
        armv7Url: '/downloads/skavia-armeabi-v7a.apk',
        armv7SizeBytes: 24956399,
        armv7Sha256Checksum: 'cd3310ee62f06011ff3adaf972a878c2438185c751f8a6a2b770e8c6b7e2652a',
      },
      ios: {
        published: Boolean(iosUrl),
        storeUrl: iosUrl,
        distributionMethod: iosUrl
          ? 'Official Apple App Store'
          : 'Planned / Pending App Store Release',
      },
    };
  }

  return {
    android: {
      published: false,
      releaseId: null,
      apkUrl: '',
      version: configuredVersion,
      buildNumber: 0,
      minSupportedBuild: 1,
      minSdkVersion: 24,
      fileName: '',
      fileSizeBytes: 0,
      sha256Checksum: '',
      signingCertSha256: null,
      releaseNotes:
        'No Android APK release published yet. Super Admins can publish signed builds from Release Management.',
      isMandatory: false,
      publishedAt: null,
      channel: 'stable',
      distributionMethod: 'Pending Official Release Publication',
      armv7Url: null,
      armv7SizeBytes: null,
      armv7Sha256Checksum: null,
    },
    ios: {
      published: Boolean(iosUrl),
      storeUrl: iosUrl,
      distributionMethod: iosUrl
        ? 'Official Apple App Store'
        : 'Planned / Pending App Store Release',
    },
  };
}

