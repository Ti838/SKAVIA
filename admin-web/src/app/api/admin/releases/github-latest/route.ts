import { NextResponse } from 'next/server';
import { withAdminRoute } from '@/server/http/guard';
import { compareSemverStrict } from '@/server/releases/release-validator';
import { newestTagWithoutApk } from '@/server/releases/release-url';

export const dynamic = 'force-dynamic';
export const maxDuration = 15;

export interface GitHubPlatformAssetInfo {
  platform: 'android' | 'windows' | 'linux' | 'macos';
  url: string;
  fileName: string;
  fileSizeBytes: number | null;
}

export interface GitHubCiRunInfo {
  runId: number;
  runNumber: number;
  status: string;
  conclusion: string | null;
  headBranch: string;
  headSha: string;
  createdAt: string;
  htmlUrl: string;
}

export interface GitHubLatestReleaseInfo {
  available: boolean;
  repo: string;
  tagName?: string;
  versionName?: string;
  apkUrl?: string;
  fileName?: string;
  fileSizeBytes?: number | null;
  publishedAt?: string | null;
  releaseNotes?: string;
  assetsByPlatform?: Partial<Record<'android' | 'windows' | 'linux' | 'macos', GitHubPlatformAssetInfo>>;
  androidVariants?: Array<{ arch: string; fileName: string; url: string; fileSizeBytes: number | null }>;
  aabAsset?: { fileName: string; url: string; fileSizeBytes: number | null } | null;
  checksumsUrl?: string | null;
  ciRun?: GitHubCiRunInfo | null;
  pendingPermanentAsset?: boolean;
  /** A newer release exists but has no Android file yet. */
  missingAndroidTag?: string | null;
}

interface GitHubReleaseAsset {
  name?: string;
  size?: number;
  browser_download_url?: string;
}

interface GitHubLatestApiPayload {
  tag_name?: string;
  name?: string;
  body?: string;
  published_at?: string;
  draft?: boolean;
  assets?: GitHubReleaseAsset[];
}

function normalizeVersionFromTag(tagName: string): string {
  return tagName.trim().replace(/^v/i, '');
}

function classifyAssetPlatform(name: string): 'android' | 'windows' | 'linux' | 'macos' | null {
  const lower = name.toLowerCase();
  if (lower.endsWith('.apk')) return 'android';
  if ((lower.includes('windows') || lower.endsWith('.exe') || lower.endsWith('.msi')) && (lower.endsWith('.exe') || lower.endsWith('.msi') || lower.endsWith('.zip'))) {
    return 'windows';
  }
  if ((lower.includes('linux') && (lower.endsWith('.deb') || lower.endsWith('.tar.gz') || lower.endsWith('.tgz'))) || lower.endsWith('.appimage') || lower.endsWith('.deb')) {
    return 'linux';
  }
  if ((lower.includes('macos') || lower.includes('darwin')) && (lower.endsWith('.dmg') || lower.endsWith('.zip'))) {
    return 'macos';
  }
  return null;
}

function pickAssetsByPlatform(assets: Array<{ name: string; url: string; size: number | null }>) {
  const map: Partial<Record<'android' | 'windows' | 'linux' | 'macos', GitHubPlatformAssetInfo>> = {};

  const androidAssets = assets.filter((a) => classifyAssetPlatform(a.name) === 'android');
  const preferredApk =
    androidAssets.find((a) => a.name.toLowerCase() === 'skavia-latest.apk') ?? androidAssets.find((a) => a.name.toLowerCase().includes('universal')) ?? androidAssets[0];
  if (preferredApk) {
    map.android = {
      platform: 'android',
      url: preferredApk.url,
      fileName: preferredApk.name,
      fileSizeBytes: preferredApk.size,
    };
  }

  const preferredExts: Record<'windows' | 'linux' | 'macos', string[]> = {
    windows: ['.exe', '.msi', '.zip'],
    linux: ['.deb', '.appimage', '.tar.gz', '.tgz'],
    macos: ['.dmg', '.zip'],
  };

  for (const plat of ['windows', 'linux', 'macos'] as const) {
    const candidates = assets.filter((a) => classifyAssetPlatform(a.name) === plat);
    const match =
      preferredExts[plat]
        .map((ext) => candidates.find((c) => c.name.toLowerCase().endsWith(ext)))
        .find(Boolean) ?? candidates[0];
    if (match) {
      map[plat] = {
        platform: plat,
        url: match.url,
        fileName: match.name,
        fileSizeBytes: match.size,
      };
    }
  }

  return map;
}

async function detectViaGitHubRestApi(repo: string): Promise<GitHubLatestReleaseInfo | null> {
  const headers: Record<string, string> = {
    Accept: 'application/vnd.github+json',
    'User-Agent': 'SKAVIA-Admin-Portal',
  };
  const token = process.env.GITHUB_TOKEN?.trim();
  if (token) {
    headers.Authorization = `Bearer ${token}`;
  }

  const [releasesRes, runsRes] = await Promise.allSettled([
    fetch(`https://api.github.com/repos/${repo}/releases?per_page=15`, {
      headers,
      cache: 'no-store',
      signal: AbortSignal.timeout(6000),
    }),
    fetch(`https://api.github.com/repos/${repo}/actions/workflows/build-android-release.yml/runs?per_page=5`, {
      headers,
      cache: 'no-store',
      signal: AbortSignal.timeout(6000),
    }),
  ]);

  let ciRun: GitHubCiRunInfo | null = null;
  if (runsRes.status === 'fulfilled' && runsRes.value.ok) {
    try {
      const runsPayload = (await runsRes.value.json()) as { workflow_runs?: Array<Record<string, unknown>> };
      const eligibleRuns = (runsPayload.workflow_runs || []).filter(
        (r) => r.head_branch === 'main' || String(r.head_branch || '').startsWith('v')
      );
      const latestRun = eligibleRuns[0] ?? runsPayload.workflow_runs?.[0];
      if (latestRun && typeof latestRun.id === 'number') {
        ciRun = {
          runId: latestRun.id,
          runNumber: Number(latestRun.run_number || 0),
          status: String(latestRun.status || 'unknown'),
          conclusion: latestRun.conclusion ? String(latestRun.conclusion) : null,
          headBranch: String(latestRun.head_branch || 'main'),
          headSha: String(latestRun.head_sha || ''),
          createdAt: String(latestRun.created_at || ''),
          htmlUrl: String(latestRun.html_url || ''),
        };
      }
    } catch {}
  }

  if (releasesRes.status !== 'fulfilled' || !releasesRes.value.ok) return null;
  const list = (await releasesRes.value.json()) as GitHubLatestApiPayload[];
  const eligible = (Array.isArray(list) ? list : [])
    .filter((r) => Boolean(r.tag_name) && !r.draft)
    .sort((a, b) => {
      const cmp = compareSemverStrict(b.tag_name || '', a.tag_name || '');
      if (cmp !== 0) return cmp;
      return new Date(b.published_at || 0).getTime() - new Date(a.published_at || 0).getTime();
    });

  const data = eligible.find((r) => {
    const assets = (Array.isArray(r.assets) ? r.assets : []).map((a) => ({
      name: a.name || '',
      url: a.browser_download_url || '',
      size: typeof a.size === 'number' ? a.size : null,
    }));
    return Object.keys(pickAssetsByPlatform(assets)).length > 0;
  });
  const missingAndroidTag = newestTagWithoutApk(eligible);
  if (!data?.tag_name) {
    return missingAndroidTag ? { available: false, repo, missingAndroidTag } : null;
  }

  const assets = (Array.isArray(data.assets) ? data.assets : [])
    .filter((a): a is GitHubReleaseAsset & { name: string; browser_download_url: string } =>
      Boolean(a.name && a.browser_download_url)
    )
    .map((a) => ({
      name: a.name,
      url: a.browser_download_url,
      size: typeof a.size === 'number' ? a.size : null,
    }));

  const assetsByPlatform = pickAssetsByPlatform(assets);
  const androidVariants = assets
    .filter((a) => a.name.toLowerCase().endsWith('.apk'))
    .map((a) => {
      const lower = a.name.toLowerCase();
      const arch = lower.includes('arm64')
        ? 'arm64-v8a'
        : lower.includes('armeabi') || lower.includes('v7a')
          ? 'armeabi-v7a'
          : lower.includes('x86_64')
            ? 'x86_64'
            : 'universal';
      return { arch, fileName: a.name, url: a.url, fileSizeBytes: a.size };
    });
  const aab = assets.find((a) => a.name.toLowerCase().endsWith('.aab'));
  const checksums = assets.find((a) => a.name.toLowerCase().includes('checksums'));
  const releaseTs = data.published_at ? new Date(data.published_at).getTime() : 0;
  const ciTs = ciRun?.createdAt ? new Date(ciRun.createdAt).getTime() : 0;
  const pendingPermanentAsset = Boolean(
    ciRun && ciRun.conclusion === 'success' && ciTs > releaseTs + 60_000
  );

  return {
    available: true,
    repo,
    tagName: data.tag_name,
    versionName: normalizeVersionFromTag(data.tag_name),
    apkUrl: assetsByPlatform.android?.url,
    fileName: assetsByPlatform.android?.fileName,
    fileSizeBytes: assetsByPlatform.android?.fileSizeBytes ?? null,
    publishedAt: data.published_at ?? null,
    releaseNotes: data.body?.trim() || '',
    assetsByPlatform,
    androidVariants,
    aabAsset: aab ? { fileName: aab.name, url: aab.url, fileSizeBytes: aab.size } : null,
    checksumsUrl: checksums?.url ?? null,
    ciRun,
    pendingPermanentAsset,
    missingAndroidTag,
  };
}

function decodeXmlEntities(input: string): string {
  return input
    .replace(/&amp;/g, '&')
    .replace(/&lt;/g, '<')
    .replace(/&gt;/g, '>')
    .replace(/&quot;/g, '"')
    .replace(/&#39;/g, "'");
}

async function detectViaGitHubAtomAndAssets(
  repo: string
): Promise<GitHubLatestReleaseInfo | null> {
  const atomRes = await fetch(`https://github.com/${repo}/releases.atom`, {
    cache: 'no-store',
    headers: {
      Accept: 'application/atom+xml, application/xml, text/xml',
      'User-Agent': 'SKAVIA-Admin-Portal',
    },
    signal: AbortSignal.timeout(5000),
  });
  if (!atomRes.ok) return null;

  const xml = await atomRes.text();
  const entryMatch = xml.match(/<entry>([\s\S]*?)<\/entry>/i);
  const entry = entryMatch?.[1];
  if (!entry) return null;

  const linkMatch = entry.match(/<link[^>]*href="[^"]*\/releases\/tag\/([^"]+)"/i);
  const tagName = linkMatch?.[1] ? decodeURIComponent(decodeXmlEntities(linkMatch[1])) : '';
  if (!tagName) return null;

  const updatedMatch = entry.match(/<updated>([^<]+)<\/updated>/i);
  const publishedAt = updatedMatch?.[1]?.trim() || null;

  const assetsRes = await fetch(
    `https://github.com/${repo}/releases/expanded_assets/${encodeURIComponent(tagName)}`,
    {
      cache: 'no-store',
      headers: {
        Accept: 'text/html',
        'User-Agent': 'SKAVIA-Admin-Portal',
      },
      signal: AbortSignal.timeout(5000),
    }
  );
  if (!assetsRes.ok) return null;

  const html = await assetsRes.text();
  const matches = Array.from(
    html.matchAll(/href="([^"]*\/releases\/download\/[^"]+)"/gi)
  );
  if (matches.length === 0) return { available: false, repo, missingAndroidTag: tagName };

  const parsedAssets = matches
    .map((m) => decodeXmlEntities(m[1] || ''))
    .filter(Boolean)
    .map((href) => {
      const url = href.startsWith('http') ? href : `https://github.com${href}`;
      const name = url.split('/').pop() || '';
      return { name, url, size: null as number | null };
    });

  const assetsByPlatform = pickAssetsByPlatform(parsedAssets);
  if (Object.keys(assetsByPlatform).length === 0) return { available: false, repo, missingAndroidTag: tagName };

  return {
    available: true,
    repo,
    tagName,
    versionName: normalizeVersionFromTag(tagName),
    apkUrl: assetsByPlatform.android?.url,
    missingAndroidTag: assetsByPlatform.android ? null : tagName,
    fileName: assetsByPlatform.android?.fileName,
    fileSizeBytes: null,
    publishedAt,
    releaseNotes: '',
    assetsByPlatform,
  };
}

export async function GET(req: Request) {
  return withAdminRoute(
    req,
    {
      permission: 'release.view',
      requirePrimarySuperAdmin: true,
    },
    async () => {
      const repo = process.env.GITHUB_RELEASES_REPO?.trim() || 'Ti838/SKAVIA';

      try {
        const fromApi = await detectViaGitHubRestApi(repo);
        if (fromApi) {
          return NextResponse.json(fromApi);
        }
      } catch {
        // Fall through to Atom feed scraper
      }

      try {
        const fromAtom = await detectViaGitHubAtomAndAssets(repo);
        if (fromAtom) {
          return NextResponse.json(fromAtom);
        }
      } catch {
        // Return unavailable cleanly
      }

      return NextResponse.json({
        available: false,
        repo,
      } satisfies GitHubLatestReleaseInfo);
    }
  );
}
