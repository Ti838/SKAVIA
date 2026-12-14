'use client';

import { useEffect, useState } from 'react';
import type { AppReleasePlatform } from '@/lib/contracts';
import type {
  DistributionInfo,
  PlatformReleaseDistribution,
} from '../data/public-site-data';

export type DeviceCategory = 'Mobile' | 'Tablet' | 'Desktop' | 'Unknown';
export type CpuArchitecture = 'arm64' | 'armv7' | 'x64' | 'x86' | 'unknown';
export type CompatibilityStatus =
  | 'android_version_supported'
  | 'android_version_below_minimum'
  | 'android_version_unknown'
  | 'incompatible_ios'
  | 'desktop_transfer'
  | 'device_unknown';

export interface DeviceTelemetry {
  isLoaded: boolean;
  os: 'Android' | 'iOS' | 'Windows' | 'macOS' | 'Linux' | 'Unknown';
  osVersion: string | null;
  architecture: CpuArchitecture;
  recommendedPlatform: AppReleasePlatform;
  isAndroid: boolean;
  isIOS: boolean;
  isDesktop: boolean;
  browser: string;
  browserVersion: string;
  deviceCategory: DeviceCategory;
  screen: {
    width: number;
    height: number;
    availWidth: number;
    availHeight: number;
    dpr: number;
    colorDepth: number;
  };
  hardware: {
    cpuCores: number | null;
    deviceMemoryGb: number | null;
    maxTouchPoints: number;
  };
  network: {
    online: boolean;
    effectiveType: '4g' | '3g' | '2g' | 'slow-2g' | 'Unknown';
    downlinkMbps: number | null;
    rttMs: number | null;
    saveData: boolean | null;
  };
  pwaFeatures: {
    serviceWorker: boolean;
    webAuthn: boolean;
    notifications: boolean;
    storageEstimate: boolean;
  };
  compatibilityStatus: CompatibilityStatus;
  estimatedAndroidVersion: number | null;
  isAndroidVersionSupported: boolean | null;
}

const INITIAL_TELEMETRY: DeviceTelemetry = {
  isLoaded: false,
  os: 'Unknown',
  osVersion: null,
  architecture: 'unknown',
  recommendedPlatform: 'android',
  isAndroid: false,
  isIOS: false,
  isDesktop: false,
  browser: 'Unknown',
  browserVersion: '',
  deviceCategory: 'Unknown',
  screen: {
    width: 0,
    height: 0,
    availWidth: 0,
    availHeight: 0,
    dpr: 1,
    colorDepth: 24,
  },
  hardware: {
    cpuCores: null,
    deviceMemoryGb: null,
    maxTouchPoints: 0,
  },
  network: {
    online: true,
    effectiveType: 'Unknown',
    downlinkMbps: null,
    rttMs: null,
    saveData: null,
  },
  pwaFeatures: {
    serviceWorker: false,
    webAuthn: false,
    notifications: false,
    storageEstimate: false,
  },
  compatibilityStatus: 'device_unknown',
  estimatedAndroidVersion: null,
  isAndroidVersionSupported: null,
};

const MIN_API_ANDROID_MAJOR: Record<number, number> = {
  24: 7,
  25: 7,
  26: 8,
  27: 8,
  28: 9,
  29: 10,
  30: 11,
  31: 12,
  32: 12,
  33: 13,
  34: 14,
  35: 15,
  36: 16,
};

export interface RawBrowserDeviceSignals {
  userAgent: string;
  platform?: string;
  maxTouchPoints?: number;
  innerWidth?: number;
  innerHeight?: number;
  uaDataArchitecture?: string;
  uaDataBitness?: string;
  uaDataPlatformVersion?: string;
  minSdkVersion?: number | null;
}

export function parseDeviceInfoFromSignals(signals: RawBrowserDeviceSignals) {
  const ua = signals.userAgent || '';
  const uaLower = ua.toLowerCase();
  const navPlat = (signals.platform || '').toLowerCase();
  const touchPoints = signals.maxTouchPoints ?? 0;
  const minSdkVersion = signals.minSdkVersion ?? 24;

  let os: DeviceTelemetry['os'] = 'Unknown';
  let osVersion: string | null = null;
  let estimatedAndroidVersion: number | null = null;

  if (/android/i.test(ua)) {
    os = 'Android';
    const match = ua.match(/android\s+([0-9.]+)/i);
    if (match?.[1]) {
      osVersion = match[1];
      const major = Number.parseInt(match[1].split('.')[0] || '0', 10);
      if (!Number.isNaN(major)) estimatedAndroidVersion = major;
    }
  } else if (
    /iphone|ipad|ipod/i.test(ua) ||
    (navPlat === 'macintel' && touchPoints > 1)
  ) {
    os = 'iOS';
    const match = ua.match(/os\s+([0-9_]+)/i);
    if (match?.[1]) osVersion = match[1].replace(/_/g, '.');
  } else if (/windows/i.test(ua) || navPlat.startsWith('win')) {
    os = 'Windows';
    if (signals.uaDataPlatformVersion) {
      const majorWin = Number.parseInt(signals.uaDataPlatformVersion.split('.')[0] || '0', 10);
      if (Number.isFinite(majorWin) && majorWin >= 13) osVersion = '11';
      else if (Number.isFinite(majorWin) && majorWin >= 1) osVersion = '10';
    }
    if (!osVersion) {
      if (/windows nt 10\.0/i.test(ua)) osVersion = '10 / 11';
      else if (/windows nt 6\.3/i.test(ua)) osVersion = '8.1';
      else if (/windows nt 6\.1/i.test(ua)) osVersion = '7';
    }
  } else if (/macintosh|mac os x/i.test(ua) || navPlat.includes('mac')) {
    os = 'macOS';
    const match = ua.match(/mac os x\s+([0-9_.]+)/i);
    if (match?.[1]) osVersion = match[1].replace(/_/g, '.');
  } else if (/linux|x11/i.test(ua) || navPlat.includes('linux')) {
    os = 'Linux';
  }

  let architecture: CpuArchitecture = 'unknown';
  const hiArch = (signals.uaDataArchitecture || '').toLowerCase();
  const hiBit = (signals.uaDataBitness || '').toLowerCase();
  if (hiArch === 'arm') {
    architecture = hiBit === '32' ? 'armv7' : 'arm64';
  } else if (hiArch === 'x86') {
    architecture = hiBit === '32' ? 'x86' : 'x64';
  } else if (/aarch64|arm64/i.test(uaLower) || /aarch64|arm64/i.test(navPlat)) {
    architecture = 'arm64';
  } else if (/armv7|armeabi/i.test(uaLower)) {
    architecture = 'armv7';
  } else if (/x86_64|amd64|win64|wow64|x64/i.test(uaLower) || /x86_64|win64/i.test(navPlat)) {
    architecture = 'x64';
  } else if (/i686|i386|win32/i.test(uaLower)) {
    architecture = os === 'Windows' && /win64|wow64/i.test(uaLower) ? 'x64' : 'x86';
  } else if (os === 'iOS') {
    architecture = 'arm64';
  }

  const isAndroid = os === 'Android';
  const isIOS = os === 'iOS';
  const isDesktop = os === 'Windows' || os === 'macOS' || os === 'Linux';

  const recommendedPlatform: AppReleasePlatform =
    os === 'Windows'
      ? 'windows'
      : os === 'Linux'
        ? 'linux'
        : os === 'macOS'
          ? 'macos'
          : os === 'iOS'
            ? 'ios'
            : 'android';

  const minAndroidMajor =
    minSdkVersion === null ? null : MIN_API_ANDROID_MAJOR[minSdkVersion] ?? null;
  const isAndroidVersionSupported =
    isAndroid && estimatedAndroidVersion !== null && minAndroidMajor !== null
      ? estimatedAndroidVersion >= minAndroidMajor
      : null;

  let browser = 'Unknown';
  let browserVersion = '';
  if (/edg\//i.test(ua)) {
    browser = 'Microsoft Edge';
    browserVersion = ua.match(/edg\/([0-9.]+)/i)?.[1] || '';
  } else if (/samsungbrowser/i.test(ua)) {
    browser = 'Samsung Internet';
    browserVersion = ua.match(/samsungbrowser\/([0-9.]+)/i)?.[1] || '';
  } else if (/chrome|crios/i.test(ua)) {
    browser = 'Google Chrome';
    browserVersion = ua.match(/(?:chrome|crios)\/([0-9.]+)/i)?.[1] || '';
  } else if (/firefox|fxios/i.test(ua)) {
    browser = 'Mozilla Firefox';
    browserVersion = ua.match(/(?:firefox|fxios)\/([0-9.]+)/i)?.[1] || '';
  } else if (/safari/i.test(ua) && !/chrome/i.test(ua)) {
    browser = 'Apple Safari';
    browserVersion = ua.match(/version\/([0-9.]+)/i)?.[1] || '';
  } else if (/opera|opr/i.test(ua)) {
    browser = 'Opera';
    browserVersion = ua.match(/(?:opera|opr)\/([0-9.]+)/i)?.[1] || '';
  }

  const w = signals.innerWidth ?? 1280;
  const h = signals.innerHeight ?? 800;
  let deviceCategory: DeviceCategory = 'Desktop';
  if (isAndroid || isIOS) {
    deviceCategory = w >= 768 && h >= 900 ? 'Tablet' : 'Mobile';
  } else if (touchPoints > 0 && w <= 768) {
    deviceCategory = 'Mobile';
  } else if (touchPoints > 0 && w >= 768 && w <= 1024 && os !== 'Windows') {
    deviceCategory = 'Tablet';
  }

  const compatibilityStatus: CompatibilityStatus = isIOS
    ? 'incompatible_ios'
    : isDesktop
      ? 'desktop_transfer'
      : !isAndroid
        ? 'device_unknown'
        : isAndroidVersionSupported === true
          ? 'android_version_supported'
          : isAndroidVersionSupported === false
            ? 'android_version_below_minimum'
            : 'android_version_unknown';

  return {
    os,
    osVersion,
    architecture,
    recommendedPlatform,
    isAndroid,
    isIOS,
    isDesktop,
    browser,
    browserVersion,
    deviceCategory,
    estimatedAndroidVersion,
    isAndroidVersionSupported,
    compatibilityStatus,
  };
}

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
      const arm64Note =
        telemetry.architecture === 'arm64'
          ? ' Your Windows ARM64 device can run the x64 build via built-in Windows x64 emulation.'
          : '';
      return {
        verdictTone: 'ready',
        badgeLabel: 'Windows Native Build Ready',
        headline: `${osFull} detected — SKAVIA Windows Desktop v${platDist.version} is ready`,
        explanation:
          `Your PC runs Windows, and the verified Windows x64 portable release archive (${platDist.fileName || 'SKAVIA-Windows-x64.zip'}) is live with SHA-256 verification.` +
          arm64Note,
        actionHint: 'Download the Windows ZIP below, extract the folder, and run skavia.exe — or scan the Android QR code for mobile.',
      };
    }
    return {
      verdictTone: 'info',
      badgeLabel: 'Windows Build Not Yet Published',
      headline: `${osFull} detected — Desktop build pending Super Admin publication`,
      explanation:
        'Your PC is running Windows. The Windows x64 desktop build is compiled in CI, awaiting Super Admin publication, or you can scan the QR code to install SKAVIA on your Android phone.',
      actionHint: 'Switch to the Android tab / QR code for immediate mobile access, or check back once Windows is published.',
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
        badgeLabel: 'Linux Native Build Ready',
        headline: `${osFull} detected — SKAVIA Linux GTK3 Desktop v${platDist.version} is ready`,
        explanation:
          `Your Linux system matches the live SHA-256 verified x64 desktop bundle (${platDist.fileName || 'SKAVIA-Linux-x64.tar.gz'}). GTK 3 runtime is required.`,
        actionHint: 'Download the .tar.gz bundle below, extract it, and run ./skavia from the extracted folder.',
      };
    }
    return {
      verdictTone: 'info',
      badgeLabel: 'Linux Build Not Yet Published',
      headline: `${osFull} detected — Linux bundle pending Super Admin publication`,
      explanation:
        'Your system is running Linux. Once Super Admin publishes the Linux x64 GTK3 bundle from Release Management, the direct download activates automatically here.',
      actionHint: 'Transfer the signed Android APK via QR code for your smartphone in the meantime.',
    };
  }

  if (telemetry.os === 'Android') {
    const minSdk = platDist?.minSdkVersion ?? distribution?.android.minSdkVersion ?? 24;
    if (!platDist?.published || !platDist.downloadUrl) {
      return {
        verdictTone: 'warning',
        badgeLabel: 'Android Release Pending',
        headline: `${osFull} detected — No Android APK published yet`,
        explanation:
          'Your device runs Android, but Super Admin has not published an active Android release yet.',
        actionHint: 'Wait for the Super Admin team to publish an official signed APK.',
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
      badgeLabel: 'Android Universal APK Ready',
      headline: `${osFull} ${telemetry.deviceCategory} detected — Direct signed APK ready`,
      explanation:
        `Your Android device meets SKAVIA minimum requirements (API ${minSdk}+) and supports the official universal signed APK (ARM64 + ARMv7).`,
      actionHint: 'Tap Download Universal APK below and allow installation from your browser when prompted.',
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
      badgeLabel: 'Requires Apple Developer Signing',
      headline: `${osFull} detected — iOS awaiting Apple Developer Program release`,
      explanation:
        'iPhone & iPad do not install Android APKs or unsigned binaries. Native iOS builds pass macOS CI validation and require an Apple Developer account, certificates & App Store review before public installation.',
      actionHint: 'Use SKAVIA on Android, Windows Desktop, or Linux Desktop right now until Apple TestFlight/App Store goes live.',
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

export function useDeviceDetection(minSdkVersion: number | null = 24): DeviceTelemetry {
  const [telemetry, setTelemetry] = useState<DeviceTelemetry>(INITIAL_TELEMETRY);

  useEffect(() => {
    if (typeof window === 'undefined' || typeof navigator === 'undefined') {
      return;
    }

    let cancelled = false;
    const ua = navigator.userAgent || '';
    const navPlatform = navigator.platform || '';
    const touchPoints = navigator.maxTouchPoints || 0;

    const screenInfo = {
      width: window.screen?.width || window.innerWidth,
      height: window.screen?.height || window.innerHeight,
      availWidth: window.screen?.availWidth || window.innerWidth,
      availHeight: window.screen?.availHeight || window.innerHeight,
      dpr: window.devicePixelRatio || 1,
      colorDepth: window.screen?.colorDepth || 24,
    };

    const navAny = navigator as unknown as {
      deviceMemory?: number;
      userAgentData?: {
        getHighEntropyValues?: (hints: string[]) => Promise<{
          architecture?: string;
          bitness?: string;
          platformVersion?: string;
        }>;
      };
    };

    const connAny = (
      navigator as unknown as {
        connection?: {
          effectiveType?: string;
          downlink?: number;
          rtt?: number;
          saveData?: boolean;
        };
      }
    ).connection;

    let effectiveType: DeviceTelemetry['network']['effectiveType'] = 'Unknown';
    if (
      connAny?.effectiveType &&
      ['4g', '3g', '2g', 'slow-2g'].includes(connAny.effectiveType)
    ) {
      effectiveType = connAny.effectiveType as DeviceTelemetry['network']['effectiveType'];
    }

    const basePayload = {
      isLoaded: true,
      screen: screenInfo,
      hardware: {
        cpuCores: navigator.hardwareConcurrency || null,
        deviceMemoryGb: typeof navAny.deviceMemory === 'number' ? navAny.deviceMemory : null,
        maxTouchPoints: touchPoints,
      },
      network: {
        online: navigator.onLine,
        effectiveType,
        downlinkMbps: typeof connAny?.downlink === 'number' ? connAny.downlink : null,
        rttMs: typeof connAny?.rtt === 'number' ? connAny.rtt : null,
        saveData: typeof connAny?.saveData === 'boolean' ? connAny.saveData : null,
      },
      pwaFeatures: {
        serviceWorker: 'serviceWorker' in navigator,
        webAuthn: 'credentials' in navigator && typeof PublicKeyCredential !== 'undefined',
        notifications: 'Notification' in window,
        storageEstimate: 'storage' in navigator && typeof navigator.storage?.estimate === 'function',
      },
    };

    const initialParsed = parseDeviceInfoFromSignals({
      userAgent: ua,
      platform: navPlatform,
      maxTouchPoints: touchPoints,
      innerWidth: window.innerWidth,
      innerHeight: window.innerHeight,
      minSdkVersion,
    });

    setTelemetry({ ...basePayload, ...initialParsed });

    if (typeof navAny.userAgentData?.getHighEntropyValues === 'function') {
      navAny.userAgentData
        .getHighEntropyValues(['architecture', 'bitness', 'platformVersion'])
        .then((hints) => {
          if (cancelled) return;
          const enriched = parseDeviceInfoFromSignals({
            userAgent: ua,
            platform: navPlatform,
            maxTouchPoints: touchPoints,
            innerWidth: window.innerWidth,
            innerHeight: window.innerHeight,
            uaDataArchitecture: hints.architecture,
            uaDataBitness: hints.bitness,
            uaDataPlatformVersion: hints.platformVersion,
            minSdkVersion,
          });
          setTelemetry({ ...basePayload, ...enriched });
        })
        .catch(() => undefined);
    }

    return () => {
      cancelled = true;
    };
  }, [minSdkVersion]);

  return telemetry;
}
