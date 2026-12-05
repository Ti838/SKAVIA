import { NextResponse } from 'next/server';
import { withAdminRoute } from '@/server/http/guard';

export const dynamic = 'force-dynamic';
export const maxDuration = 15;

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
  prerelease?: boolean;
  assets?: GitHubReleaseAsset[];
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
}

function normalizeVersionFromTag(tagName: string): string {
  return tagName.trim().replace(/^v/i, '');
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

  const assets = Array.isArray(data.assets) ? data.assets : [];
  const apkAsset =
    assets.find((a) => a.name === 'skavia-latest.apk' && a.browser_download_url) ??
    assets.find((a) => a.name?.toLowerCase().endsWith('.apk') && a.browser_download_url);

  if (!apkAsset?.browser_download_url) return null;

  return {
    available: true,
    repo,
    tagName: data.tag_name,
    versionName: normalizeVersionFromTag(data.tag_name),
    apkUrl: apkAsset.browser_download_url,
    fileName: apkAsset.name || 'skavia-latest.apk',
    fileSizeBytes: typeof apkAsset.size === 'number' ? apkAsset.size : null,
    publishedAt: data.published_at ?? null,
    releaseNotes: data.body?.trim() || '',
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

function parseSizeLabelToBytes(label: string): number | null {
  const m = label.trim().match(/^([\d.]+)\s*(Bytes|KB|MB|GB)$/i);
  if (!m?.[1] || !m?.[2]) return null;
  const num = Number.parseFloat(m[1]);
  if (!Number.isFinite(num)) return null;
  const unit = m[2].toUpperCase();
  if (unit === 'BYTES') return Math.round(num);
  if (unit === 'KB') return Math.round(num * 1024);
  if (unit === 'MB') return Math.round(num * 1024 * 1024);
  if (unit === 'GB') return Math.round(num * 1024 * 1024 * 1024);
  return null;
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

  let apkUrl = `https://github.com/${repo}/releases/download/${encodeURIComponent(tagName)}/skavia-latest.apk`;
  let fileName = 'skavia-latest.apk';
  let fileSizeBytes: number | null = null;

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
  const assetMatches = Array.from(
    html.matchAll(/href="([^"]*\/releases\/download\/[^"]+\.apk)"/gi)
  );
  if (assetMatches.length === 0) return null;

  const preferredHref =
    assetMatches.find((m) => Boolean(m[1]?.endsWith('/skavia-latest.apk')))?.[1] ||
    assetMatches[0]?.[1];
  if (!preferredHref) return null;
  const resolvedHref = decodeXmlEntities(preferredHref);
  apkUrl = resolvedHref.startsWith('http')
    ? resolvedHref
    : `https://github.com${resolvedHref}`;
  fileName = apkUrl.split('/').pop() || 'skavia-latest.apk';

  const sizeMatch = html.match(/([\d.]+\s*(?:Bytes|KB|MB|GB))/i);
  if (sizeMatch?.[1]) {
    fileSizeBytes = parseSizeLabelToBytes(sizeMatch[1]);
  }

  return {
    available: true,
    repo,
    tagName,
    versionName: normalizeVersionFromTag(tagName),
    apkUrl,
    fileName,
    fileSizeBytes,
    publishedAt,
    releaseNotes: '',
  };
}

async function detectViaGitHubRedirect(repo: string): Promise<GitHubLatestReleaseInfo | null> {
  const latestRes = await fetch(`https://github.com/${repo}/releases/latest`, {
    method: 'HEAD',
    redirect: 'manual',
    cache: 'no-store',
    headers: { 'User-Agent': 'SKAVIA-Admin-Portal' },
    signal: AbortSignal.timeout(5000),
  });

  const location = latestRes.headers.get('location') || '';
  const match = location.match(/\/releases\/tag\/([^/?#]+)$/);
  if (!match?.[1]) return null;

  const tagName = decodeURIComponent(match[1]);
  const apkUrl = `https://github.com/${repo}/releases/download/${encodeURIComponent(tagName)}/skavia-latest.apk`;

  const assetRes = await fetch(apkUrl, {
    method: 'HEAD',
    redirect: 'manual',
    cache: 'no-store',
    headers: { 'User-Agent': 'SKAVIA-Admin-Portal' },
    signal: AbortSignal.timeout(5000),
  });
  if (!assetRes.ok && assetRes.status !== 302 && assetRes.status !== 301) {
    return null;
  }

  return {
    available: true,
    repo,
    tagName,
    versionName: normalizeVersionFromTag(tagName),
    apkUrl,
    fileName: 'skavia-latest.apk',
    fileSizeBytes: null,
    publishedAt: null,
    releaseNotes: '',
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
        const fromAtom = await detectViaGitHubAtomAndAssets(repo);
        if (fromAtom) {
          return NextResponse.json(fromAtom);
        }
      } catch {
        // Fall through to REST API and redirect probe
      }

      try {
        const fromApi = await detectViaGitHubRestApi(repo);
        if (fromApi) {
          return NextResponse.json(fromApi);
        }
      } catch {
        // Fall through to redirect probe
      }

      try {
        const fromRedirect = await detectViaGitHubRedirect(repo);
        if (fromRedirect) {
          return NextResponse.json(fromRedirect);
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
