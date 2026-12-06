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
        arm64SizeBytes: 27007320,
        arm64Sha256Checksum: '93422088ad66e026cc3739fc46edbc64a768c75fb4c88d13448fa12b8c11a525',
        armv7Url: '/downloads/skavia-armeabi-v7a.apk',
        armv7SizeBytes: 24956718,
        armv7Sha256Checksum: 'c4e71ba89e8c9e0579db1a88c8e2a1160a17593c89535500c62aa612d11667d0',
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
        fileSizeBytes: 47985534,
        sha256Checksum: '42c298d32b8137c135bbf30e50f989ce1303af2aebac52516ab7fe0a3547b3ca',
        signingCertSha256: 'a6c6ad658e258775d27e56e280f75c61f707aa8c27de62274e3ebd0a6f0c02c1',
        releaseNotes: 'Configured official Android distribution release.',
        isMandatory: false,
        publishedAt: new Date().toISOString(),
        channel: 'stable',
        distributionMethod: 'Configured Signed Android Distribution URL',
        arm64Url: '/downloads/skavia-arm64-v8a.apk',
        arm64SizeBytes: 27007320,
        arm64Sha256Checksum: '93422088ad66e026cc3739fc46edbc64a768c75fb4c88d13448fa12b8c11a525',
        armv7Url: '/downloads/skavia-armeabi-v7a.apk',
        armv7SizeBytes: 24956718,
        armv7Sha256Checksum: 'c4e71ba89e8c9e0579db1a88c8e2a1160a17593c89535500c62aa612d11667d0',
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

