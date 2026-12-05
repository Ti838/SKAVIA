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
        arm64SizeBytes: 26941474,
        arm64Sha256Checksum: 'f4a85bfb8313ddbbe3687324523b1e183fabbce9ddfc7ceb9393bd7b93cc087a',
        armv7Url: '/downloads/skavia-armeabi-v7a.apk',
        armv7SizeBytes: 24940009,
        armv7Sha256Checksum: '1ebdf64f58cd769907e2f5b8e37b0b6d8e4055a055a4b4a10541ea3bcae1cda7',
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
        fileSizeBytes: 47903028,
        sha256Checksum: 'd3b7306a9c72acc35fd02fa3c4e08219eb08d8e5632f886a9662f6eb8887dec0',
        signingCertSha256: 'a6c6ad658e258775d27e56e280f75c61f707aa8c27de62274e3ebd0a6f0c02c1',
        releaseNotes: 'Configured official Android distribution release.',
        isMandatory: false,
        publishedAt: new Date().toISOString(),
        channel: 'stable',
        distributionMethod: 'Configured Signed Android Distribution URL',
        arm64Url: '/downloads/skavia-arm64-v8a.apk',
        arm64SizeBytes: 26941474,
        arm64Sha256Checksum: 'f4a85bfb8313ddbbe3687324523b1e183fabbce9ddfc7ceb9393bd7b93cc087a',
        armv7Url: '/downloads/skavia-armeabi-v7a.apk',
        armv7SizeBytes: 24940009,
        armv7Sha256Checksum: '1ebdf64f58cd769907e2f5b8e37b0b6d8e4055a055a4b4a10541ea3bcae1cda7',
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

