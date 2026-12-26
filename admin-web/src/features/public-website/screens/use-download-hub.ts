'use client';

import { useEffect, useRef, useState } from 'react';
import type { AppReleasePlatform } from '@/lib/contracts';
import { formatBytes } from '@/lib/formatters';
import { useSakugaToast } from '@/components/sakuga';
import { INITIAL_DISTRIBUTION, type DistributionInfo, type PlatformReleaseDistribution } from '../data/public-site-data';
import { getPlatformDistributionEntry, useDeviceDetection } from '../hooks/use-device-detection';

export const PLATFORM_TABS: Array<{
  key: AppReleasePlatform;
  label: string;
  shortLabel: string;
  installSteps: Array<{ step: string; title: string; desc: string }>;
}> = [
  {
    key: 'android',
    label: 'Android',
    shortLabel: 'Android',
    installSteps: [
      {
        step: '01',
        title: 'Download the APK',
        desc: 'Tap the download button on this page, or scan the QR code with your phone.',
      },
      {
        step: '02',
        title: 'Open Downloaded File',
        desc: 'Find the SKAVIA .apk file in the Files or Downloads folder on your phone when the download finishes.',
      },
      {
        step: '03',
        title: 'Allow Installation',
        desc: 'If Android displays "Install unknown apps", tap Settings and toggle "Allow from this source" for your browser.',
      },
      {
        step: '04',
        title: 'Launch & Sign In',
        desc: 'Install SKAVIA, open it and sign in.',
      },
    ],
  },
  {
    key: 'windows',
    label: 'Windows',
    shortLabel: 'Windows',
    installSteps: [
      {
        step: '01',
        title: 'Download Windows ZIP',
        desc: 'Download the official SKAVIA-Windows-x64.zip bundle directly from this hub.',
      },
      {
        step: '02',
        title: 'Extract All Files',
        desc: 'Right-click the downloaded ZIP file and click "Extract All..." to a permanent folder (e.g. C:\\SKAVIA).',
      },
      {
        step: '03',
        title: 'Run skavia.exe',
        desc: 'Keep all .dll files and the data folder next to skavia.exe, then double-click skavia.exe to launch.',
      },
      {
        step: '04',
        title: 'SmartScreen Note',
        desc: 'If Windows SmartScreen prompts for an uncertificated binary, verify our published SHA-256 first, then click More info -> Run anyway.',
      },
    ],
  },
  {
    key: 'linux',
    label: 'Linux',
    shortLabel: 'Linux',
    installSteps: [
      {
        step: '01',
        title: 'Download Linux Tarball',
        desc: 'Download the SHA-256 verified SKAVIA-Linux-x64.tar.gz bundle built for x86_64 GTK3 Linux.',
      },
      {
        step: '02',
        title: 'Verify Checksum',
        desc: 'Run sha256sum SKAVIA-Linux-x64.tar.gz and confirm it matches the checksum displayed above.',
      },
      {
        step: '03',
        title: 'Extract Bundle',
        desc: 'Run mkdir -p ~/skavia-app && tar -xzf SKAVIA-Linux-x64.tar.gz -C ~/skavia-app.',
      },
      {
        step: '04',
        title: 'Launch SKAVIA',
        desc: 'Ensure libgtk-3-0 is installed, then run ~/skavia-app/skavia.',
      },
    ],
  },
  {
    key: 'macos',
    label: 'macOS',
    shortLabel: 'macOS',
    installSteps: [
      {
        step: '01',
        title: 'Not available yet',
        desc: 'The Mac app has not been released.',
      },
      {
        step: '02',
        title: 'Check back here',
        desc: 'The download will appear on this page.',
      },
      {
        step: '03',
        title: 'Use another device',
        desc: 'You can use SKAVIA on Android, Windows or Linux.',
      },
      {
        step: '04',
        title: 'Need help?',
        desc: 'Contact us and we will help you book.',
      },
    ],
  },
  {
    key: 'ios',
    label: 'iPhone / iPad',
    shortLabel: 'iOS',
    installSteps: [
      {
        step: '01',
        title: 'Not available yet',
        desc: 'The iPhone and iPad app is not on the App Store yet.',
      },
      {
        step: '02',
        title: 'Check back here',
        desc: 'The App Store link will appear on this page.',
      },
      {
        step: '03',
        title: 'Use another device',
        desc: 'You can use SKAVIA on Android, Windows or Linux.',
      },
      {
        step: '04',
        title: 'Need help?',
        desc: 'Contact us and we will help you book.',
      },
    ],
  },
];

export function platformTitle(platform: AppReleasePlatform): string {
  switch (platform) {
    case 'windows':
      return 'Windows';
    case 'linux':
      return 'Linux';
    case 'macos':
      return 'macOS Universal Desktop';
    case 'ios':
      return 'iPhone & iPad (iOS)';
    default:
      return 'Android Mobile';
  }
}

/** What DownloadHubScreen knows and does; the screen itself only lays it out. */
export function useDownloadHub({
  initialDistribution = INITIAL_DISTRIBUTION,
}: {
  initialDistribution?: DistributionInfo;
}) {
  const { showToast } = useSakugaToast();

  const [distribution, setDistribution] = useState<DistributionInfo>(initialDistribution);

  const androidDist = getPlatformDistributionEntry(distribution, 'android');

  const detection = useDeviceDetection(androidDist?.minSdkVersion ?? 24);

  const [selectedPlatform, setSelectedPlatform] = useState<AppReleasePlatform>('android');

  const userPickedTabRef = useRef(false);

  const [copiedSha, setCopiedSha] = useState(false);

  // Sync automatically to detected OS once loaded, unless user manually clicked a tab
  useEffect(() => {
    if (detection.isLoaded && !userPickedTabRef.current) {
      setSelectedPlatform(detection.recommendedPlatform);
    }
  }, [detection.isLoaded, detection.recommendedPlatform]);

  // Refresh live multi-platform snapshot from /api/public/distribution on mount
  useEffect(() => {
    fetch('/api/public/distribution', { cache: 'no-store' })
      .then((res) => (res.ok ? res.json() : null))
      .then((data: DistributionInfo | null) => {
        if (data?.android) {
          setDistribution(data);
        }
      })
      .catch(() => null);
  }, []);

  const currentDist: PlatformReleaseDistribution = getPlatformDistributionEntry(
    distribution,
    selectedPlatform
  ) ?? {
    platform: selectedPlatform,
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
    arch: null,
    installerType: null,
    releaseNotes: null,
    isMandatory: false,
    publishedAt: null,
    channel: 'stable',
    distributionMethod: 'Pending Publication',
    signingStatus:
      selectedPlatform === 'ios' || selectedPlatform === 'macos'
        ? 'apple_signing_required'
        : 'unpublished',
  };

  const androidDownloadRelative = androidDist?.downloadUrl || distribution.android.apkUrl || '';

  const [androidQrFullUrl, setAndroidQrFullUrl] = useState(
    androidDownloadRelative.startsWith('http')
      ? androidDownloadRelative
      : androidDownloadRelative
        ? `https://skavia-bd.vercel.app${androidDownloadRelative}`
        : ''
  );

  useEffect(() => {
    if (typeof window !== 'undefined' && androidDownloadRelative) {
      if (
        androidDownloadRelative.startsWith('http://') ||
        androidDownloadRelative.startsWith('https://')
      ) {
        setAndroidQrFullUrl(androidDownloadRelative);
      } else {
        setAndroidQrFullUrl(`${window.location.origin}${androidDownloadRelative}`);
      }
    }
  }, [androidDownloadRelative]);

  const isPublished = Boolean(currentDist.published && currentDist.downloadUrl);

  const versionLabel = currentDist.version ? `v${currentDist.version}` : 'Pending';

  const buildLabel =
    currentDist.buildNumber && currentDist.buildNumber > 0
      ? `#${currentDist.buildNumber}`
      : 'Unpublished';

  const sizeLabel =
    currentDist.fileSizeBytes && currentDist.fileSizeBytes > 0
      ? formatBytes(currentDist.fileSizeBytes, 1)
      : 'Not published';

  const publishedDateLabel = currentDist.publishedAt
    ? new Intl.DateTimeFormat('en-GB', { dateStyle: 'medium', timeZone: 'UTC' }).format(
        new Date(currentDist.publishedAt)
      )
    : 'Pending Publication';

  const baseTabMeta =
    PLATFORM_TABS.find((t) => t.key === selectedPlatform) ?? PLATFORM_TABS[0]!;

  const activeInstallerType = (currentDist.installerType || '').toLowerCase();

  const activeTabMeta = (() => {
    if (selectedPlatform === 'windows' && (activeInstallerType === 'exe' || activeInstallerType === 'msi')) {
      return {
        ...baseTabMeta,
        installSteps: [
          { step: '01', title: 'Download Setup Installer', desc: 'Download the official SKAVIA-Windows-x64-Setup.exe installer directly from this hub.' },
          { step: '02', title: 'Run 1-Click Setup', desc: 'Double-click the .exe installer and follow the quick wizard (no manual folder unzipping needed).' },
          { step: '03', title: 'SmartScreen Verification', desc: 'If Windows Defender SmartScreen prompts on first run, verify our published SHA-256 above and click More info -> Run anyway.' },
          { step: '04', title: 'Launch Desktop App', desc: 'Open SKAVIA directly from your Start Menu or Desktop shortcut and sign in.' },
        ],
      };
    }
    if (selectedPlatform === 'linux' && activeInstallerType === 'deb') {
      return {
        ...baseTabMeta,
        installSteps: [
          { step: '01', title: 'Download .deb App Package', desc: 'Download SKAVIA-Linux-x64.deb verified with SHA-256 for Ubuntu, Debian, and Linux Mint.' },
          { step: '02', title: 'Verify Checksum', desc: 'Optional: run sha256sum SKAVIA-Linux-x64.deb and confirm it matches the checksum above.' },
          { step: '03', title: 'One-Step Install', desc: 'Double-click to install via Software Center or run sudo apt install ./SKAVIA-Linux-x64.deb.' },
          { step: '04', title: 'Launch from App Menu', desc: 'Open SKAVIA from your Applications launcher or run skavia in terminal.' },
        ],
      };
    }
    return baseTabMeta;
  })();

  const handleCopySha = (hash: string) => {
    try {
      navigator.clipboard.writeText(hash);
      setCopiedSha(true);
      showToast('SHA-256 hash copied to clipboard', 'success');
      setTimeout(() => setCopiedSha(false), 2500);
    } catch {
      showToast('Unable to copy checksum', 'info');
    }
  };

  const handleDownloadClick = () => {
    showToast(
      `Starting SKAVIA ${platformTitle(selectedPlatform)} download...`,
      'success',
      3500
    );
  };

  const isAppleUnpublished =
    (selectedPlatform === 'ios' || selectedPlatform === 'macos') && !isPublished;

  return {
    distribution,
    androidDist,
    detection,
    selectedPlatform,
    setSelectedPlatform,
    userPickedTabRef,
    copiedSha,
    setCopiedSha,
    currentDist,
    androidQrFullUrl,
    isPublished,
    versionLabel,
    buildLabel,
    sizeLabel,
    publishedDateLabel,
    activeInstallerType,
    activeTabMeta,
    handleCopySha,
    handleDownloadClick,
    isAppleUnpublished,
  };
}
