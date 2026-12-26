import { z } from 'zod';

export const APP_RELEASE_PLATFORMS = ['android', 'windows', 'linux', 'macos', 'ios'] as const;

export type AppReleasePlatform = (typeof APP_RELEASE_PLATFORMS)[number];

export const APP_RELEASE_CHANNELS = ['stable', 'beta', 'internal'] as const;

export type AppReleaseChannel = (typeof APP_RELEASE_CHANNELS)[number];

export const APP_RELEASE_STATUSES = [
  'draft',
  'validated',
  'published',
  'suspended',
  'archived',
] as const;

export type AppReleaseStatus = (typeof APP_RELEASE_STATUSES)[number];

export const RELEASE_TELEMETRY_EVENT_TYPES = [
  'update_check',
  'download_started',
  'download_completed',
  'checksum_verified',
  'checksum_failed',
  'installer_launched',
  'install_failed',
  'app_active',
] as const;

export type ReleaseTelemetryEventType = (typeof RELEASE_TELEMETRY_EVENT_TYPES)[number];

export const ReleaseUploadSessionSchema = z.object({
  platform: z.enum(APP_RELEASE_PLATFORMS).default('android'),
  fileName: z
    .string()
    .trim()
    .min(5)
    .max(200)
    .regex(
      /\.(apk|zip|tar\.gz|tgz|appimage|deb|exe|msi|dmg|ipa)$/i,
      'Only supported application release packages (.apk, .exe, .msi, .deb, .AppImage, .zip, .tar.gz, .dmg, .ipa) are permitted.'
    ),
  fileSizeBytes: z
    .number()
    .int()
    .positive()
    .max(250 * 1024 * 1024, 'Release package exceeds maximum 250 MB upload cap.'),
  channel: z.enum(APP_RELEASE_CHANNELS).default('stable'),
});

export const ReleaseCreateSchema = z
  .object({
    platform: z.enum(APP_RELEASE_PLATFORMS).default('android'),
    storagePath: z.string().trim().min(5).max(600),
    fileName: z.string().trim().min(5).max(200),
    arch: z.string().trim().max(32).optional(),
    installerType: z.string().trim().max(32).optional(),
    channel: z.enum(APP_RELEASE_CHANNELS).default('stable'),
    versionName: z
      .string()
      .trim()
      .min(1)
      .max(60)
      .regex(/^[0-9]+\.[0-9]+(\.[0-9]+)?([\-+._A-Za-z0-9]*)?$/, 'Invalid semantic version string.'),
    buildNumber: z.number().int().positive(),
    minSupportedBuild: z.number().int().positive(),
    releaseNotes: z.string().trim().min(10).max(5000),
    isMandatory: z.boolean().default(false),
    notifyUsers: z.boolean().default(true),
    publishImmediately: z.boolean().default(false),
    allowInitialSigningPin: z.boolean().default(false),
  })
  .refine((data) => data.minSupportedBuild <= data.buildNumber, {
    message: 'Minimum supported build cannot exceed the release build number.',
    path: ['minSupportedBuild'],
  });

export const ReleaseLifecycleActionSchema = z.discriminatedUnion('action', [
  z.object({
    action: z.literal('validate'),
    allowInitialSigningPin: z.boolean().optional(),
  }),
  z.object({
    action: z.literal('publish'),
    notifyUsers: z.boolean().optional(),
    confirmed: z.literal(true),
    idempotencyKey: z.string().trim().min(6).max(120).optional(),
  }),
  z.object({
    action: z.literal('suspend'),
    reason: z.string().trim().min(5).max(500),
    confirmed: z.literal(true),
  }),
  z.object({
    action: z.literal('rollback'),
    targetReleaseId: z.string().uuid(),
    reason: z.string().trim().min(5).max(500),
    confirmed: z.literal(true),
  }),
  z.object({
    action: z.literal('archive'),
    confirmed: z.literal(true),
  }),
]);

export const ReleaseSigningPinSchema = z.object({
  expectedPackageName: z
    .string()
    .trim()
    .min(3)
    .max(150)
    .default('com.example.skavia'),
  pinnedSigningCertSha256: z
    .string()
    .trim()
    .toLowerCase()
    .regex(/^[a-f0-9]{64}$/, 'Certificate fingerprint must be a 64-character lowercase SHA-256 hex digest.'),
  notes: z.string().trim().max(300).optional(),
  confirmed: z.literal(true),
});

export const PublicReleaseTelemetrySchema = z.object({
  releaseId: z.string().uuid().optional().nullable(),
  platform: z.enum(APP_RELEASE_PLATFORMS).default('android'),
  channel: z.enum(APP_RELEASE_CHANNELS).default('stable'),
  installedBuild: z.number().int().nonnegative().optional(),
  installedVersion: z.string().trim().max(60).optional(),
  targetBuild: z.number().int().positive().optional(),
  eventType: z.enum(RELEASE_TELEMETRY_EVENT_TYPES),
  deviceFingerprintHash: z.string().trim().max(64).optional(),
  androidApiLevel: z.number().int().min(19).max(99).optional(),
  metadata: z.record(z.unknown()).optional(),
});
