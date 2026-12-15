import { NextResponse } from 'next/server';
import { getAdminRepository } from '@/server/db/store-factory';

export const dynamic = 'force-dynamic';
export const maxDuration = 60;

function contentTypeForReleaseFile(fileName: string): string {
  const lower = fileName.toLowerCase();
  if (lower.endsWith('.apk')) return 'application/vnd.android.package-archive';
  if (lower.endsWith('.exe')) return 'application/vnd.microsoft.portable-executable';
  if (lower.endsWith('.msi')) return 'application/x-msi';
  if (lower.endsWith('.deb')) return 'application/vnd.debian.binary-package';
  if (lower.endsWith('.zip')) return 'application/zip';
  if (lower.endsWith('.tar.gz') || lower.endsWith('.tgz')) return 'application/gzip';
  return 'application/octet-stream';
}

export async function GET(
  _req: Request,
  context: { params: Promise<{ releaseId: string }> }
) {
  const { releaseId } = await context.params;
  if (!/^[0-9a-f-]{36}$/i.test(releaseId)) {
    return NextResponse.json(
      { error: { code: 'INVALID_RELEASE_ID', message: 'Invalid release identifier.' } },
      { status: 400 }
    );
  }

  const repo = getAdminRepository();
  const release = await repo.getReleaseById(releaseId);

  if (!release) {
    return NextResponse.json(
      { error: { code: 'RELEASE_NOT_FOUND', message: 'App release not found.' } },
      { status: 404 }
    );
  }

  if (release.status !== 'published') {
    return NextResponse.json(
      {
        error: {
          code: 'RELEASE_NOT_PUBLICLY_AVAILABLE',
          message: `Release status "${release.status}" is not cleared for public download.`,
        },
      },
      { status: 403 }
    );
  }

  const signedOrMemoryUrl = await repo.createPublishedApkSignedUrl(
    release.storage_path,
    release.file_name
  );

  try {
    await repo.recordReleaseTelemetryEvent({
      releaseId: release.release_id,
      platform: release.platform,
      channel: release.channel,
      targetBuild: release.build_number,
      eventType: 'download_started',
      metadata: { via: 'public_download_route', platform: release.platform },
    });
  } catch {
    // Best-effort telemetry; never block binary delivery
  }

  if (signedOrMemoryUrl.startsWith('memory://')) {
    const bytes = await repo.readApkObjectBytes(release.storage_path);
    return new NextResponse(new Uint8Array(bytes), {
      status: 200,
      headers: {
        'Content-Type': contentTypeForReleaseFile(release.file_name),
        'Content-Length': String(bytes.length),
        'Content-Disposition': `attachment; filename="${release.file_name}"`,
        'X-Content-Sha256': release.sha256_checksum,
        'Cache-Control': 'no-store',
      },
    });
  }

  let targetUrl = signedOrMemoryUrl;
  if (!targetUrl.startsWith('http://') && !targetUrl.startsWith('https://')) {
    targetUrl = new URL(
      targetUrl.startsWith('/') ? targetUrl : `/${targetUrl}`,
      _req.url
    ).toString();
  }

  // Stream binary directly through skavia-bd.vercel.app so browsers never navigate to GitHub
  try {
    const upstream = await fetch(targetUrl, {
      redirect: 'follow',
      cache: 'no-store',
    });

    if (!upstream.ok || !upstream.body) {
      return NextResponse.json(
        {
          error: {
            code: 'UPSTREAM_DOWNLOAD_FAILED',
            message: `Release binary could not be streamed (HTTP ${upstream.status}).`,
          },
        },
        { status: 502 }
      );
    }

    const headers = new Headers();
    headers.set('Content-Type', contentTypeForReleaseFile(release.file_name));
    headers.set(
      'Content-Disposition',
      `attachment; filename="${release.file_name.replace(/"/g, '')}"`
    );
    const upstreamLen = upstream.headers.get('content-length');
    if (upstreamLen) {
      headers.set('Content-Length', upstreamLen);
    }
    headers.set('X-Content-Sha256', release.sha256_checksum);
    headers.set('X-Content-Type-Options', 'nosniff');
    headers.set('Cache-Control', 'no-store');

    return new NextResponse(upstream.body, {
      status: 200,
      headers,
    });
  } catch {
    return NextResponse.json(
      {
        error: {
          code: 'UPSTREAM_DOWNLOAD_UNAVAILABLE',
          message: 'Unable to stream release binary from origin storage.',
        },
      },
      { status: 502 }
    );
  }
}
