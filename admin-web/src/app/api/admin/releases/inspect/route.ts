import { NextResponse } from 'next/server';
import { z } from 'zod';
import { APP_RELEASE_CHANNELS, APP_RELEASE_PLATFORMS } from '@/lib/contracts';
import { withAdminRoute } from '@/server/http/guard';
import { inspectApkBuffer } from '@/server/releases/apk-inspector';
import { inspectDesktopBundleBuffer } from '@/server/releases/desktop-inspector';

export const dynamic = 'force-dynamic';
export const maxDuration = 60;

const InspectSchema = z.object({
  platform: z.enum(APP_RELEASE_PLATFORMS).default('android'),
  storagePath: z.string().trim().min(5).max(600),
  channel: z.enum(APP_RELEASE_CHANNELS).default('stable'),
  fileName: z.string().trim().max(200).optional(),
  versionName: z.string().trim().max(60).optional(),
  buildNumber: z.number().int().positive().optional(),
});

export async function POST(req: Request) {
  return withAdminRoute(
    req,
    {
      permission: 'release.manage',
      requireStepUp: true,
      requirePrimarySuperAdmin: true,
    },
    async ({ repo }) => {
      const body = await req.json();
      const input = InspectSchema.parse(body);

      const [bytes, signingPolicy, existingReleases] = await Promise.all([
        repo.readApkObjectBytes(input.storagePath),
        repo.getReleaseSigningPolicy(),
        repo.listReleases({ platform: input.platform, channel: input.channel }),
      ]);

      const highestBuild = existingReleases.reduce(
        (max, r) => Math.max(max, r.build_number),
        0
      );

      if (input.platform === 'android') {
        const inspected = inspectApkBuffer(bytes);
        const effectivePin =
          signingPolicy.pinnedSigningCertSha256?.toLowerCase() ||
          process.env.SKAVIA_APK_SIGNING_CERT_SHA256?.trim().toLowerCase() ||
          null;

        const duplicateBuild = existingReleases.some(
          (r) => r.build_number === inspected.buildNumber
        );

        const warnings: string[] = [];
        const blockers: string[] = [];

        if (inspected.packageName !== signingPolicy.expectedPackageName) {
          blockers.push(
            `Wrong package ID "${inspected.packageName}". Expected "${signingPolicy.expectedPackageName}".`
          );
        }
        if (!inspected.signingCertSha256) {
          blockers.push('APK lacks a verified APK Signature Scheme v2/v3 X.509 signing certificate.');
        } else if (effectivePin && inspected.signingCertSha256 !== effectivePin) {
          blockers.push(
            `Signing certificate mismatch (${inspected.signingCertSha256.slice(0, 12)}... vs pinned ${effectivePin.slice(0, 12)}...).`
          );
        } else if (!effectivePin && inspected.signingCertSha256) {
          warnings.push(
            'No certificate pin configured yet. Publishing/saving this release can pin this signing certificate automatically.'
          );
        }
        if (duplicateBuild) {
          blockers.push(`Build #${inspected.buildNumber} already exists in channel "${input.channel}".`);
        } else if (highestBuild > 0 && inspected.buildNumber <= highestBuild) {
          blockers.push(
            `Build #${inspected.buildNumber} does not advance past latest build #${highestBuild} on "${input.channel}".`
          );
        }

        return NextResponse.json({
          inspected: {
            ...inspected,
            platform: 'android',
            arch: 'universal-arm',
            installerType: 'apk',
            inspectionKind: 'android_apk',
          },
          signingPolicy,
          compatibility: {
            canSaveDraft: blockers.length === 0,
            requiresInitialPinConfirmation: !effectivePin && Boolean(inspected.signingCertSha256),
            blockers,
            warnings,
            highestExistingBuild: highestBuild,
          },
        });
      }

      const desktop = inspectDesktopBundleBuffer({
        bytes,
        platform: input.platform,
        storagePath: input.storagePath,
        fileName: input.fileName,
        versionName: input.versionName,
        buildNumber: input.buildNumber ?? (highestBuild > 0 ? highestBuild + 1 : undefined),
      });

      const warnings: string[] = [];
      const blockers: string[] = [];

      if (input.platform === 'macos' || input.platform === 'ios') {
        warnings.push(
          'Apple Developer signing & notarization certificates are not pinned on this bundle. Verify Gatekeeper / App Store requirements before public rollout.'
        );
      }
      if (existingReleases.some((r) => r.build_number === desktop.buildNumber)) {
        blockers.push(`Build #${desktop.buildNumber} already exists for ${input.platform} ("${input.channel}").`);
      }

      return NextResponse.json({
        inspected: {
          platform: desktop.platform,
          arch: desktop.arch,
          installerType: desktop.installerType,
          inspectionKind: 'desktop_bundle',
          packageName: desktop.packageName,
          versionName: desktop.versionName,
          buildNumber: desktop.buildNumber,
          minSdkVersion: null,
          targetSdkVersion: null,
          fileSizeBytes: desktop.fileSizeBytes,
          sha256Checksum: desktop.sha256Checksum,
          signingCertSha256: null,
          signingCertSubject: null,
          signingSchemes: ['sha256'],
          hasAndroidManifest: false,
          hasDex: false,
        },
        signingPolicy,
        compatibility: {
          canSaveDraft: blockers.length === 0,
          requiresInitialPinConfirmation: false,
          blockers,
          warnings,
          highestExistingBuild: highestBuild,
        },
      });
    }
  );
}
