import { createHash } from 'node:crypto';
import type { AppReleasePlatform } from '@/lib/contracts';
import { ReleaseValidationError } from './release-validator';

export interface InspectedDesktopBundleMetadata {
  platform: AppReleasePlatform;
  packageName: string;
  versionName: string;
  buildNumber: number;
  arch: string;
  installerType: string;
  fileName: string;
  fileSizeBytes: number;
  sha256Checksum: string;
}

export function defaultDesktopPackageName(platform: AppReleasePlatform): string {
  switch (platform) {
    case 'windows':
      return 'com.skavia.desktop.windows';
    case 'linux':
      return 'com.skavia.desktop.linux';
    case 'macos':
      return 'com.skavia.desktop.macos';
    case 'ios':
      return 'com.skavia.mobile.ios';
    default:
      return 'com.example.skavia';
  }
}

export function inferDesktopMetaFromPath(
  storagePathOrFileName: string,
  platform: AppReleasePlatform
): { fileName: string; versionHint: string; arch: string; installerType: string } {
  const cleanName =
    storagePathOrFileName.split('?')[0]?.split('/').pop()?.trim() ||
    `skavia-${platform}-release`;
  const lower = cleanName.toLowerCase();

  let installerType = 'archive';
  if (lower.endsWith('.tar.gz') || lower.endsWith('.tgz')) installerType = 'tar.gz';
  else if (lower.endsWith('.zip')) installerType = 'zip';
  else if (lower.endsWith('.appimage')) installerType = 'appimage';
  else if (lower.endsWith('.deb')) installerType = 'deb';
  else if (lower.endsWith('.msi')) installerType = 'msi';
  else if (lower.endsWith('.exe')) installerType = 'exe';
  else if (lower.endsWith('.dmg')) installerType = 'dmg';
  else if (lower.endsWith('.apk')) installerType = 'apk';

  let arch = 'x64';
  if (lower.includes('universal')) arch = 'universal';
  else if (lower.includes('arm64') || lower.includes('aarch64')) arch = 'arm64';

  const verMatch = storagePathOrFileName.match(/v(\d+\.\d+\.\d+)/i);
  const versionHint = verMatch?.[1] || '1.0.16';

  return { fileName: cleanName, versionHint, arch, installerType };
}

export function inspectDesktopBundleBuffer(params: {
  bytes: Buffer;
  platform: AppReleasePlatform;
  storagePath: string;
  fileName?: string;
  versionName?: string;
  buildNumber?: number;
}): InspectedDesktopBundleMetadata {
  const { bytes, platform, storagePath } = params;
  if (!bytes || bytes.length < 16) {
    throw new ReleaseValidationError(
      'INVALID_RELEASE_BUNDLE',
      'Downloaded desktop package is empty or truncated.',
      422
    );
  }

  const inferred = inferDesktopMetaFromPath(params.fileName || storagePath, platform);
  const lower = inferred.fileName.toLowerCase();

  // Verify container magic bytes so corrupt HTML error pages are rejected immediately
  const isZip = bytes[0] === 0x50 && bytes[1] === 0x4b; // PK
  const isGzip = bytes[0] === 0x1f && bytes[1] === 0x8b;
  const isPeExe = bytes[0] === 0x4d && bytes[1] === 0x5a; // MZ
  const isMsiOle = bytes[0] === 0xd0 && bytes[1] === 0xcf && bytes[2] === 0x11 && bytes[3] === 0xe0;
  const isElf = bytes[0] === 0x7f && bytes[1] === 0x45 && bytes[2] === 0x4c && bytes[3] === 0x46;
  const isArDeb = bytes.subarray(0, 7).toString('ascii') === '!<arch>';

  if (platform === 'windows' && !(isZip || isPeExe || isMsiOle)) {
    throw new ReleaseValidationError(
      'INVALID_WINDOWS_BUNDLE',
      `Windows release "${inferred.fileName}" failed container signature check (expected .exe, .msi, or .zip binary).`,
      422
    );
  }

  if (platform === 'linux' && !(isGzip || isElf || isArDeb || isZip)) {
    throw new ReleaseValidationError(
      'INVALID_LINUX_BUNDLE',
      `Linux release "${inferred.fileName}" failed container signature check (expected .deb, .tar.gz, or AppImage binary).`,
      422
    );
  }

  if (platform === 'macos' && !(isZip || lower.endsWith('.dmg'))) {
    throw new ReleaseValidationError(
      'INVALID_MACOS_BUNDLE',
      `macOS release "${inferred.fileName}" failed container check (expected .zip or .dmg).`,
      422
    );
  }

  const sha256Checksum = createHash('sha256').update(bytes).digest('hex').toLowerCase();
  const parsedVersion = params.versionName?.trim() || inferred.versionHint;
  const parts = parsedVersion.split('.').map((n) => Number.parseInt(n, 10));
  const derivedBuild =
    parts.length === 3 && parts.every((n) => Number.isFinite(n))
      ? (parts[0] ?? 1) * 10000 + (parts[1] ?? 0) * 100 + (parts[2] ?? 0)
      : 1000;

  return {
    platform,
    packageName: defaultDesktopPackageName(platform),
    versionName: parsedVersion,
    buildNumber: params.buildNumber && params.buildNumber > 0 ? params.buildNumber : Math.max(2000, derivedBuild),
    arch: inferred.arch,
    installerType: inferred.installerType,
    fileName: inferred.fileName,
    fileSizeBytes: bytes.length,
    sha256Checksum,
  };
}
