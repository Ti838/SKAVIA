import { NextResponse } from 'next/server';
import {
  APP_RELEASE_PLATFORMS,
  ReleaseCreateSchema,
  type AppReleasePlatform,
} from '@/lib/contracts';
import type { AppReleaseDto } from '@/lib/types';
import { withAdminRoute } from '@/server/http/guard';
import { inspectApkBuffer } from '@/server/releases/apk-inspector';
import { inspectDesktopBundleBuffer } from '@/server/releases/desktop-inspector';
import {
  assertDesktopReleaseValid,
  assertReleaseMatchesApkAndPolicy,
} from '@/server/releases/release-validator';
import { invalidatePublicReleaseSnapshotCache } from '@/server/releases/public-release-snapshot';

export const dynamic = 'force-dynamic';
export const maxDuration = 60;

export async function GET(req: Request) {
  return withAdminRoute(
    req,
    {
      permission: 'release.view',
      requirePrimarySuperAdmin: true,
    },
    async ({ repo }) => {
      const url = new URL(req.url);
      const rawPlatform = url.searchParams.get('platform')?.trim().toLowerCase();
      const platformFilter: AppReleasePlatform | undefined =
        rawPlatform && APP_RELEASE_PLATFORMS.includes(rawPlatform as AppReleasePlatform)
          ? (rawPlatform as AppReleasePlatform)
          : undefined;

      const [releases, signingPolicy, analytics] = await Promise.all([
        repo.listReleases(platformFilter ? { platform: platformFilter } : undefined),
        repo.getReleaseSigningPolicy(),
        repo.getReleaseAnalytics(platformFilter ? { platform: platformFilter } : undefined),
      ]);

      const currentByPlatform: Partial<Record<AppReleasePlatform, AppReleaseDto | null>> = {};
      for (const plat of APP_RELEASE_PLATFORMS) {
        currentByPlatform[plat] =
          releases.find(
            (r) =>
              r.platform === plat &&
              r.channel === 'stable' &&
              r.status === 'published' &&
              r.is_current
          ) ?? null;
      }

      const currentStable = currentByPlatform.android ?? null;

      return NextResponse.json({
        releases,
        currentStable,
        currentByPlatform,
        signingPolicy,
        analytics,
      });
    }
  );
}

export async function POST(req: Request) {
  return withAdminRoute(
    req,
    {
      permission: 'release.manage',
      requireStepUp: true,
      requirePrimarySuperAdmin: true,
    },
    async ({ repo, session, ipAddress, correlationId }) => {
      const body = await req.json();
      const input = ReleaseCreateSchema.parse(body);

      const [existingReleases, signingPolicy, binaryBytes] = await Promise.all([
        repo.listReleases({ platform: input.platform }),
        repo.getReleaseSigningPolicy(),
        repo.readApkObjectBytes(input.storagePath),
      ]);

      let created: AppReleaseDto;

      if (input.platform === 'android') {
        const inspected = inspectApkBuffer(binaryBytes);

        assertReleaseMatchesApkAndPolicy({
          inspected,
          input: {
            versionName: input.versionName,
            buildNumber: input.buildNumber,
            channel: input.channel,
            allowInitialSigningPin: input.allowInitialSigningPin,
          },
          existingReleases,
          signingPolicy,
        });

        // Automatically lock the first verified certificate pin if explicitly confirmed and unset
        if (
          !signingPolicy.pinnedSigningCertSha256 &&
          inspected.signingCertSha256 &&
          input.allowInitialSigningPin
        ) {
          await repo.upsertReleaseSigningPolicy({
            expectedPackageName: signingPolicy.expectedPackageName,
            pinnedSigningCertSha256: inspected.signingCertSha256,
            actorUserId: session.userId,
          });
        }

        created = await repo.createReleaseRecord({
          platform: 'android',
          channel: input.channel,
          packageName: inspected.packageName,
          versionName: inspected.versionName,
          buildNumber: inspected.buildNumber,
          minSupportedBuild: input.minSupportedBuild,
          minSdkVersion: inspected.minSdkVersion,
          targetSdkVersion: inspected.targetSdkVersion,
          releaseNotes: input.releaseNotes,
          isMandatory: input.isMandatory,
          notifyUsers: input.notifyUsers,
          status: 'validated',
          storagePath: input.storagePath,
          fileName: input.fileName,
          fileSizeBytes: inspected.fileSizeBytes,
          sha256Checksum: inspected.sha256Checksum,
          signingCertSha256: inspected.signingCertSha256 ?? '',
          signingSchemes: inspected.signingSchemes,
          arch: input.arch || 'universal-arm',
          installerType: input.installerType || 'apk',
          actorUserId: session.userId,
        });
      } else {
        const inspectedDesktop = inspectDesktopBundleBuffer({
          bytes: binaryBytes,
          platform: input.platform,
          storagePath: input.storagePath,
          fileName: input.fileName,
          versionName: input.versionName,
          buildNumber: input.buildNumber,
        });

        assertDesktopReleaseValid({
          platform: input.platform,
          channel: input.channel,
          packageName: inspectedDesktop.packageName,
          versionName: input.versionName,
          buildNumber: input.buildNumber,
          sha256Checksum: inspectedDesktop.sha256Checksum,
          fileSizeBytes: inspectedDesktop.fileSizeBytes,
          existingReleases,
        });

        created = await repo.createReleaseRecord({
          platform: input.platform,
          channel: input.channel,
          packageName: inspectedDesktop.packageName,
          versionName: input.versionName,
          buildNumber: input.buildNumber,
          minSupportedBuild: input.minSupportedBuild,
          minSdkVersion: null,
          targetSdkVersion: null,
          releaseNotes: input.releaseNotes,
          isMandatory: input.isMandatory,
          notifyUsers: false,
          status: 'validated',
          storagePath: input.storagePath,
          fileName: input.fileName || inspectedDesktop.fileName,
          fileSizeBytes: inspectedDesktop.fileSizeBytes,
          sha256Checksum: inspectedDesktop.sha256Checksum,
          signingCertSha256: '',
          signingSchemes: ['sha256'],
          arch: input.arch || inspectedDesktop.arch,
          installerType: input.installerType || inspectedDesktop.installerType,
          actorUserId: session.userId,
        });
      }

      await repo.writeAuditLog({
        userId: session.userId,
        action: 'release.draft.validated',
        entityType: 'app_release',
        entityId: created.release_id,
        details: {
          correlation_id: correlationId,
          platform: created.platform,
          channel: created.channel,
          version_name: created.version_name,
          build_number: created.build_number,
          sha256_checksum: created.sha256_checksum,
          signing_cert_sha256: created.signing_cert_sha256,
        },
        ipAddress,
      });

      if (!input.publishImmediately) {
        return NextResponse.json({ release: created, notifiedUsersCount: 0 }, { status: 201 });
      }

      const publishedResult = await repo.publishRelease({
        releaseId: created.release_id,
        actorUserId: session.userId,
        notifyUsers: input.platform === 'android' ? input.notifyUsers : false,
      });
      invalidatePublicReleaseSnapshotCache();

      await repo.writeAuditLog({
        userId: session.userId,
        action: 'release.published',
        entityType: 'app_release',
        entityId: publishedResult.release.release_id,
        details: {
          correlation_id: correlationId,
          platform: publishedResult.release.platform,
          channel: publishedResult.release.channel,
          version_name: publishedResult.release.version_name,
          build_number: publishedResult.release.build_number,
          is_mandatory: publishedResult.release.is_mandatory,
          notified_users_count: publishedResult.notifiedUsersCount,
        },
        ipAddress,
      });

      return NextResponse.json(publishedResult, { status: 201 });
    }
  );
}
