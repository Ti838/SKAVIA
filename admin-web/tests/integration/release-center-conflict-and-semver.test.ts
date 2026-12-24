import { describe, expect, it } from 'vitest';
import {
  assertPublishSequenceAllowed,
  compareSemverStrict,
  pickAuthoritativeCurrentRelease,
  ReleaseValidationError,
} from '@/server/releases/release-validator';
import type { AppReleaseDto, ReleaseSigningPolicyDto } from '@/lib/types';

function makeRelease(overrides: Partial<AppReleaseDto>): AppReleaseDto {
  return {
    release_id: 'rel-1',
    platform: 'android',
    arch: 'universal',
    installer_type: 'apk',
    channel: 'stable',
    package_name: 'com.example.skavia',
    version_name: '1.0.1',
    build_number: 2,
    min_supported_build: 1,
    min_sdk_version: 24,
    target_sdk_version: 35,
    release_notes: 'Release notes for test.',
    is_mandatory: false,
    status: 'published',
    is_current: true,
    storage_bucket: 'app-releases',
    storage_path: 'https://github.com/Ti838/SKAVIA/releases/download/v1.0.1/skavia-latest.apk',
    file_name: 'skavia-latest.apk',
    file_size_bytes: 49000000,
    sha256_checksum: 'a'.repeat(64),
    signing_cert_sha256: 'b'.repeat(64),
    signing_schemes: ['v2', 'v3'],
    notify_users: true,
    notifications_dispatched_at: null,
    rolled_back_from_release_id: null,
    suspension_reason: null,
    created_by: 'admin-1',
    validated_by: 'admin-1',
    published_by: 'admin-1',
    validated_at: '2026-12-20T00:00:00Z',
    published_at: '2026-12-20T00:00:00Z',
    suspended_at: null,
    archived_at: null,
    created_at: '2026-12-20T00:00:00Z',
    updated_at: '2026-12-20T00:00:00Z',
    ...overrides,
  };
}

const policy: ReleaseSigningPolicyDto = {
  expectedPackageName: 'com.example.skavia',
  pinnedSigningCertSha256: 'b'.repeat(64),
  updatedAt: null,
  updatedBy: null,
};

describe('SKAVIA Release Center — Semver Authority & Conflict Prevention', () => {
  it('compares semantic versions numerically rather than lexicographically', () => {
    expect(compareSemverStrict('1.0.10', '1.0.2')).toBe(1);
    expect(compareSemverStrict('v1.0.2', '1.0.2')).toBe(0);
    expect(compareSemverStrict('1.0.1', '1.0.2')).toBe(-1);
  });

  it('picks the authoritative current release by highest build_number + semver regardless of array order', () => {
    const older = makeRelease({ release_id: 'r1', version_name: '1.0.1', build_number: 2, is_current: true });
    const newer = makeRelease({ release_id: 'r2', version_name: '1.0.2', build_number: 3, is_current: true });
    const picked = pickAuthoritativeCurrentRelease([older, newer], 'android', 'stable');
    expect(picked?.release_id).toBe('r2');
  });

  it('rejects re-publishing an already published release with ALREADY_PUBLISHED', () => {
    const live = makeRelease({ release_id: 'r1', status: 'published', is_current: true });
    expect(() =>
      assertPublishSequenceAllowed({
        target: live,
        existingReleases: [live],
        signingPolicy: policy,
      })
    ).toThrowError(ReleaseValidationError);
  });

  it('rejects publishing a lower or duplicate buildNumber / semver against active production', () => {
    const live = makeRelease({ release_id: 'r1', version_name: '1.0.2', build_number: 3, status: 'published', is_current: true });
    const lowerCandidate = makeRelease({ release_id: 'r2', version_name: '1.0.1', build_number: 2, status: 'validated', is_current: false });
    expect(() =>
      assertPublishSequenceAllowed({
        target: lowerCandidate,
        existingReleases: [live, lowerCandidate],
        signingPolicy: policy,
      })
    ).toThrow(/Normal publish cannot lower or duplicate/);
  });

  it('allows publishing a strictly higher validated build with matching package & signing cert', () => {
    const live = makeRelease({ release_id: 'r1', version_name: '1.0.1', build_number: 2, status: 'published', is_current: true });
    const next = makeRelease({ release_id: 'r2', version_name: '1.0.2', build_number: 3, status: 'validated', is_current: false });
    expect(() =>
      assertPublishSequenceAllowed({
        target: next,
        existingReleases: [live, next],
        signingPolicy: policy,
      })
    ).not.toThrow();
  });
});