import { ReleaseValidationError } from './release-validator';

const ALLOWED_GITHUB_HOSTS = new Set([
  'github.com',
  'objects.githubusercontent.com',
  'release-assets.githubusercontent.com',
  'github-releases.githubusercontent.com',
]);

export function assertTrustedReleaseUrl(rawUrl: string): URL {
  let parsed: URL;
  try {
    parsed = new URL(rawUrl);
  } catch {
    throw new ReleaseValidationError(
      'INVALID_RELEASE_URL',
      'Release download URL is malformed.',
      400
    );
  }

  if (parsed.protocol !== 'https:') {
    throw new ReleaseValidationError(
      'INSECURE_RELEASE_URL',
      'External release URLs must use HTTPS.',
      400
    );
  }

  const host = parsed.hostname.toLowerCase();
  const allowedRepo = (process.env.GITHUB_RELEASES_REPO?.trim() || 'Ti838/SKAVIA').toLowerCase();
  const supabaseEnvUrl =
    process.env.NEXT_PUBLIC_SUPABASE_URL?.trim() ||
    process.env.SUPABASE_URL?.trim() ||
    '';

  let supabaseHost: string | null = null;
  if (supabaseEnvUrl) {
    try {
      supabaseHost = new URL(supabaseEnvUrl).hostname.toLowerCase();
    } catch {
      supabaseHost = null;
    }
  }

  if (host === 'github.com') {
    const normalizedPath = parsed.pathname.toLowerCase();
    if (!normalizedPath.startsWith(`/${allowedRepo}/releases/download/`)) {
      throw new ReleaseValidationError(
        'UNTRUSTED_RELEASE_HOST',
        `GitHub release URL must belong to repository "${process.env.GITHUB_RELEASES_REPO?.trim() || 'Ti838/SKAVIA'}".`,
        403
      );
    }
    return parsed;
  }

  if (ALLOWED_GITHUB_HOSTS.has(host)) {
    return parsed;
  }

  if (supabaseHost && host === supabaseHost) {
    return parsed;
  }

  throw new ReleaseValidationError(
    'UNTRUSTED_RELEASE_HOST',
    `External release URL host "${host}" is not in the trusted release CDN allowlist.`,
    403
  );
}

/**
 * The tag of the newest release when it has no Android file yet, else null.
 * `releases` is newest first. The file is usually still uploading.
 */
export function newestTagWithoutApk(
  releases: Array<{ tag_name?: string; assets?: Array<{ name?: string }> }>
): string | null {
  const newest = releases[0];
  if (!newest?.tag_name) return null;
  const hasApk = (newest.assets ?? []).some((a) => a.name?.toLowerCase().endsWith('.apk'));
  return hasApk ? null : newest.tag_name;
}
