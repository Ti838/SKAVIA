#!/usr/bin/env node
/**
 * SKAVIA Release & Multi-Platform Metadata Consistency Verifier
 * Ensures pubspec.yaml, admin-web/package.json, CHANGELOG.md, Gradle, and GitHub workflows stay aligned.
 */
import fs from 'node:fs';
import path from 'node:path';

const root = process.cwd();

function read(rel) {
  return fs.readFileSync(path.join(root, rel), 'utf8');
}

const errors = [];

const pubspec = read('pubspec.yaml');
const verMatch = pubspec.match(/^version:\s*(\d+\.\d+\.\d+)\+(\d+)\s*$/m);
if (!verMatch) {
  errors.push('pubspec.yaml must declare version: X.Y.Z+BUILD');
}
const versionName = verMatch?.[1] ?? '';
const buildNumber = verMatch?.[2] ?? '';

const adminPkg = JSON.parse(read('admin-web/package.json'));
if (!/^\d+\.\d+\.\d+$/.test(adminPkg.version || '')) {
  errors.push('admin-web/package.json must declare a valid semver version');
}

const gradle = read('android/app/build.gradle.kts');
if (!gradle.includes('applicationId = "com.example.skavia"')) {
  errors.push('android/app/build.gradle.kts missing expected applicationId declaration');
}
if (!gradle.includes('minSdk = 24') || !gradle.includes('targetSdk = 36')) {
  errors.push('android/app/build.gradle.kts minSdk/targetSdk drifted from verified API 24/36 baseline');
}

const changelog = read('CHANGELOG.md');
if (versionName && !changelog.includes(versionName)) {
  errors.push(`CHANGELOG.md does not document current Flutter release version ${versionName}`);
}

if (versionName && !fs.existsSync(path.join(root, `docs/release-notes/${versionName}.md`))) {
  errors.push(`Write docs/release-notes/${versionName}.md in plain words. People read it before they update.`);
}

// A split APK of build 17 was published as 2017. Android and the portal refuse a lower number after it.
if (buildNumber && Number(buildNumber) < 2021) {
  errors.push('pubspec.yaml build number must be 2021 or higher');
}

const requiredWorkflows = [
  '.github/workflows/ci.yml',
  '.github/workflows/build-android-release.yml',
  '.github/workflows/release-ios.yml',
  '.github/workflows/release-windows.yml',
  '.github/workflows/release-linux.yml',
  '.github/workflows/release-macos.yml',
];

for (const wf of requiredWorkflows) {
  if (!fs.existsSync(path.join(root, wf))) {
    errors.push(`Missing required workflow: ${wf}`);
  }
}

const clientEnv = read('.env.example');
if (clientEnv.includes('SSLCOMMERZ_STORE_PASSWD') || clientEnv.includes('SUPABASE_SERVICE_ROLE_KEY')) {
  errors.push('.env.example must not declare server-only payment or service-role secrets');
}

if (errors.length > 0) {
  console.error('Release consistency check FAILED:');
  for (const err of errors) console.error(' - ' + err);
  process.exit(1);
}

console.log(`OK: SKAVIA Release Consistency verified (App ${versionName}+${buildNumber}, Web ${adminPkg.version}, 6 GitHub workflows, clean env separation).`);
