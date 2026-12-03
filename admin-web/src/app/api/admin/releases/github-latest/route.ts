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

async function detectViaGitHubRedirect(repo: string): Promise<GitHubLatestReleaseInfo | null> {
  const latestRes = await fetch(`https://github.com/${repo}/releases/latest`, {
    method: 'HEAD',
    redirect: 'manual',
    cache: 'no-store',
    headers: { 'User-Agent': 'SKAVIA-Admin-Portal' },
    signal: AbortSignal.timeout(6000),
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
    signal: AbortSignal.timeout(6000),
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
      permission: 'release.manage',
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
