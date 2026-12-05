import fs from 'node:fs';
import path from 'node:path';
import { describe, expect, it } from 'vitest';

const REPO_ROOT = path.resolve(__dirname, '..', '..', '..');

describe('SKAVIA Phase 9 - Production Release Readiness & Hygiene', () => {
  it('excludes server payment merchant secrets from Flutter client .env.example', () => {
    const clientEnvTemplate = fs.readFileSync(path.join(REPO_ROOT, '.env.example'), 'utf8');

    expect(clientEnvTemplate).not.toContain('SSLCOMMERZ_STORE_PASSWD');
    expect(clientEnvTemplate).not.toContain('SSLCOMMERZ_STORE_ID');
    expect(clientEnvTemplate).toContain('SKAVIA_WEB_ORIGIN');
    expect(clientEnvTemplate).toContain('SUPABASE_URL');
    expect(clientEnvTemplate).toContain('SUPABASE_ANON_KEY');
  });

  it('documents required SMS OTP, email, and governance keys in admin-web/.env.example', () => {
    const serverEnvTemplate = fs.readFileSync(
      path.join(REPO_ROOT, 'admin-web', '.env.example'),
      'utf8'
    );

    expect(serverEnvTemplate).toContain('SUPABASE_SERVICE_ROLE_KEY');
    expect(serverEnvTemplate).toContain('ADMIN_SESSION_SECRET');
    expect(serverEnvTemplate).toContain('SMS_PROVIDER');
    expect(serverEnvTemplate).toContain('SSLCOMMERZ_STORE_ID');
    expect(serverEnvTemplate).toContain('SSLCOMMERZ_STORE_PASSWD');
  });

  it('maintains contiguous numeric SQL migration parts in supabase/migrations', () => {
    const migrationsDir = path.join(REPO_ROOT, 'supabase', 'migrations');
    const files = fs
      .readdirSync(migrationsDir)
      .filter((name) => name.endsWith('.sql'))
      .sort();

    expect(files.length).toBeGreaterThanOrEqual(18);
    for (let i = 1; i <= files.length; i += 1) {
      const expectedSeq = `${String(i).padStart(6, '0')}_`;
      expect(files[i - 1]).toMatch(new RegExp(`^2026120[45]${expectedSeq}`));
    }
  });
});
