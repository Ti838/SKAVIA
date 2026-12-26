'use client';

import type { AppReleasePlatform } from '@/lib/contracts';
import type { DistributionInfo, PlatformReleaseDistribution } from '../../data/public-site-data';
import type { DeviceTelemetry } from './telemetry';

export interface PlatformRecommendation {
  verdictTone: 'ready' | 'warning' | 'info';
  badgeLabel: string;
  headline: string;
  explanation: string;
  actionHint: string;
}

export function getPlatformDistributionEntry(
  distribution: DistributionInfo | undefined,
  platform: AppReleasePlatform
): PlatformReleaseDistribution | null {
  if (!distribution) return null;
  if (distribution.platforms?.[platform]) {
    return distribution.platforms[platform] ?? null;
  }
  if (platform === 'android') {
    return {
      platform: 'android',
      published: distribution.android.published,
      releaseId: distribution.android.releaseId ?? null,
      downloadUrl: distribution.android.apkUrl ?? null,
      version: distribution.android.version,
      buildNumber: distribution.android.buildNumber ?? null,
      minSupportedBuild: distribution.android.minSupportedBuild ?? null,
      minSdkVersion: distribution.android.minSdkVersion ?? 24,
      fileName: distribution.android.fileName ?? null,
      fileSizeBytes: distribution.android.fileSizeBytes ?? null,
      sha256Checksum: distribution.android.sha256Checksum ?? null,
      signingCertSha256: distribution.android.signingCertSha256 ?? null,
      arch: 'universal-arm',
      installerType: 'apk',
      releaseNotes: distribution.android.releaseNotes ?? null,
      isMandatory: Boolean(distribution.android.isMandatory),
      publishedAt: distribution.android.publishedAt ?? null,
      channel: distribution.android.channel ?? 'stable',
      distributionMethod: distribution.android.distributionMethod,
      signingStatus: distribution.android.published ? 'signed' : 'unpublished',
    };
  }
  return null;
}

export function evaluatePlatformRecommendation(params: {
  telemetry: Pick<
    DeviceTelemetry,
    | 'os'
    | 'osVersion'
    | 'architecture'
    | 'deviceCategory'
    | 'recommendedPlatform'
    | 'isAndroidVersionSupported'
    | 'compatibilityStatus'
  >;
  distribution?: DistributionInfo;
}): PlatformRecommendation {
  const { telemetry, distribution } = params;
  const platDist = getPlatformDistributionEntry(distribution, telemetry.recommendedPlatform);
  const archTag =
    telemetry.architecture !== 'unknown' ? ` (${telemetry.architecture.toUpperCase()})` : '';
  const osFull = `${telemetry.os}${telemetry.osVersion ? ` ${telemetry.osVersion}` : ''}${archTag}`;

  if (telemetry.os === 'Windows') {
    if (platDist?.published && platDist.downloadUrl) {
      if (telemetry.architecture === 'x86') {
        return {
          verdictTone: 'warning',
          badgeLabel: 'Windows 64-bit Required',
          headline: `${osFull} detected — Official Windows bundle requires 64-bit (x64)`,
          explanation:
            `The live Windows bundle (${platDist.fileName || 'SKAVIA-Windows-x64.zip'}) requires 64-bit Windows 10 or Windows 11. 32-bit x86 systems cannot execute x64 native binaries.`,
          actionHint: 'Install on a 64-bit Windows 10/11 PC, or scan the Android QR code for your phone.',
        };
      }
      if (telemetry.osVersion === '7' || telemetry.osVersion === '8.1') {
        return {
          verdictTone: 'warning',
          badgeLabel: 'Windows 10/11 Recommended',
          headline: `${osFull} detected — Upgrade to Windows 10/11 recommended`,
          explanation:
            `The official Windows x64 desktop bundle (${platDist.fileName || 'SKAVIA-Windows-x64.zip'}) targets Windows 10 and Windows 11.`,
          actionHint: 'Use Windows 10/11 x64 for desktop, or scan the Android QR code for mobile access.',
        };
      }
      const isSetupFile = /\.(exe|msi)$/i.test(platDist.fileName ?? '');
      const arm64Note =
        telemetry.architecture === 'arm64'
          ? ' It also runs on Windows on ARM.'
          : '';
      return {
        verdictTone: 'ready',
        badgeLabel: 'Ready to install',
        headline: `SKAVIA ${platDist.version} is ready for your ${osFull} computer`,
        explanation: (isSetupFile
          ? 'Download the setup file, open it and follow the steps.'
          : 'Download the ZIP file, extract it and open skavia.exe.') + arm64Note,
        actionHint: 'Want it on your phone too? Scan the QR code.',
      };
    }
    return {
      verdictTone: 'info',
      badgeLabel: 'Coming soon',
      headline: `The Windows app is not available yet`,
      explanation:
        'You can use SKAVIA on an Android phone instead.',
      actionHint: 'Choose Android above to use SKAVIA on your phone.',
    };
  }

  if (telemetry.os === 'Linux') {
    if (platDist?.published && platDist.downloadUrl) {
      if (telemetry.architecture === 'arm64') {
        return {
          verdictTone: 'warning',
          badgeLabel: 'Linux ARM64 Architecture Note',
          headline: `${osFull} detected — Official Linux bundle targets x64`,
          explanation:
            `The live Linux desktop release (${platDist.fileName || 'SKAVIA-Linux-x64.tar.gz'}) is compiled for x86_64/x64 GTK3 Linux systems. ARM64 Linux hosts require an x64 compatibility layer or Android APK.`,
          actionHint: 'Use the Android APK tab/QR for mobile ARM64 devices, or install on an x64 Linux workstation.',
        };
      }
      return {
        verdictTone: 'ready',
        badgeLabel: 'Ready to install',
        headline: `SKAVIA ${platDist.version} is ready for your ${osFull} computer`,
        explanation: /\.deb$/i.test(platDist.fileName ?? '')
          ? 'Download the .deb file and open it with your software installer.'
          : 'Download the file, extract it and run ./skavia from the folder.',
        actionHint: 'Want it on your phone too? Scan the QR code.',
      };
    }
    return {
      verdictTone: 'info',
      badgeLabel: 'Coming soon',
      headline: `The Linux app is not available yet`,
      explanation:
        'You can use SKAVIA on an Android phone instead.',
      actionHint: 'Choose Android above to use SKAVIA on your phone.',
    };
  }

  if (telemetry.os === 'Android') {
    const minSdk = platDist?.minSdkVersion ?? distribution?.android.minSdkVersion ?? 24;
    if (!platDist?.published || !platDist.downloadUrl) {
      return {
        verdictTone: 'warning',
        badgeLabel: 'Coming soon',
        headline: 'The Android app is not available yet',
        explanation:
          'The Android app is not available to download yet.',
        actionHint: 'Please check back soon.',
      };
    }
    if (telemetry.isAndroidVersionSupported === false) {
      return {
        verdictTone: 'warning',
        badgeLabel: 'Android OS Below Minimum',
        headline: `${osFull} may be older than minimum Android requirement (API ${minSdk})`,
        explanation:
          `Your browser reports Android ${telemetry.osVersion || 'unknown'}, while SKAVIA v${platDist.version} targets Android 7.0+ (API ${minSdk}+).`,
        actionHint: 'Update Android OS if available, or test installer compatibility carefully on this device.',
      };
    }
    return {
      verdictTone: 'ready',
      badgeLabel: 'Ready to install',
      headline: `SKAVIA ${platDist.version} is ready for your phone`,
      explanation: 'Tap the download button below, then open the file.',
      actionHint: 'If Android asks, allow your browser to install apps.',
    };
  }

  if (telemetry.os === 'iOS') {
    if (distribution?.ios.published && distribution.ios.storeUrl) {
      return {
        verdictTone: 'ready',
        badgeLabel: 'App Store Listing Ready',
        headline: `${osFull} detected — Open official SKAVIA App Store release`,
        explanation:
          'Apple iPhone and iPad devices install SKAVIA strictly via TestFlight or the Apple App Store rather than direct APK downloads.',
        actionHint: 'Tap Open App Store / TestFlight below.',
      };
    }
    return {
      verdictTone: 'warning',
      badgeLabel: 'Coming soon',
      headline: 'The iPhone and iPad app is not available yet',
      explanation: 'It still has to go through the App Store.',
      actionHint: 'For now, use SKAVIA on Android, Windows or Linux.',
    };
  }

  if (telemetry.os === 'macOS') {
    if (platDist?.published && platDist.downloadUrl) {
      return {
        verdictTone: 'info',
        badgeLabel: 'macOS Apple Gatekeeper Note',
        headline: `${osFull} detected — SKAVIA macOS Universal build listed`,
        explanation:
          'Unless notarized with an active Apple Developer ID certificate, macOS Gatekeeper may require right-click -> Open on first launch.',
        actionHint: 'Check Gatekeeper signing status below before launching on your Mac.',
      };
    }
    return {
      verdictTone: 'warning',
      badgeLabel: 'Requires Apple Developer ID Notarization',
      headline: `${osFull} detected — macOS public distribution awaits Apple signing`,
      explanation:
        'macOS CI builds validate cleanly on Apple runners, but public macOS distribution requires an Apple Developer ID Application certificate & Apple notarization.',
      actionHint: 'Switch to Android, Windows, or Linux tabs below, or scan the Android QR code for your phone.',
    };
  }

  return {
    verdictTone: 'info',
    badgeLabel: 'System Telemetry Limited',
    headline: 'Choose your SKAVIA platform manually below',
    explanation:
      'Your browser restricted automatic OS detection. Select Android, Windows, or Linux directly from the platform selector below.',
    actionHint: 'Pick the platform tab that matches the device you want to install SKAVIA on.',
  };
}
