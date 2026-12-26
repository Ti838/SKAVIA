'use client';

import { useEffect, useState } from 'react';
import { type DeviceTelemetry, INITIAL_TELEMETRY, parseDeviceInfoFromSignals } from './telemetry';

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
