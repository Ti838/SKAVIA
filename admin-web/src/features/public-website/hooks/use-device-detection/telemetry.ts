'use client';

import type { AppReleasePlatform } from '@/lib/contracts';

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

export const INITIAL_TELEMETRY: DeviceTelemetry = {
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
