import { NextResponse } from 'next/server';
import { withAdminRoute } from '@/server/http/guard';

export const dynamic = 'force-dynamic';
export const maxDuration = 15;

export interface GitHubPlatformAssetInfo {
  platform: 'android' | 'windows' | 'linux' | 'macos';
  url: string;
  fileName: string;
  fileSizeBytes: number | null;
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
    androidAssets.find((a) => a.name.toLowerCase() === 'skavia-latest.apk') ?? androidAssets[0];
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

  const res = await fetch(`https://api.github.com/repos/${repo}/releases/latest`, {
    headers,
    cache: 'no-store',
    signal: AbortSignal.timeout(6000),
  });
  if (!res.ok) return null;

  const data = (await res.json()) as GitHubLatestApiPayload;
  if (!data.tag_name || data.draft) return null;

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
  if (Object.keys(assetsByPlatform).length === 0) return null;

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
  if (matches.length === 0) return null;

  const parsedAssets = matches
    .map((m) => decodeXmlEntities(m[1] || ''))
    .filter(Boolean)
    .map((href) => {
      const url = href.startsWith('http') ? href : `https://github.com${href}`;
      const name = url.split('/').pop() || '';
      return { name, url, size: null as number | null };
    });

  const assetsByPlatform = pickAssetsByPlatform(parsedAssets);
  if (Object.keys(assetsByPlatform).length === 0) return null;

  return {
    available: true,
    repo,
    tagName,
    versionName: normalizeVersionFromTag(tagName),
    apkUrl: assetsByPlatform.android?.url,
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
