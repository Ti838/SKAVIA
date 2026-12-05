import fs from 'node:fs';
import path from 'node:path';
import { describe, expect, it } from 'vitest';

const ADMIN_WEB_ROOT = path.resolve(__dirname, '../..');
const REPO_ROOT = path.resolve(ADMIN_WEB_ROOT, '..');

describe('SKAVIA Final Production Completeness, Diagrams & Branding Parity', () => {
  it('enforces Migration 17 completeness tables, triggers, RLS, and pg_cron purge schedule', () => {
    const mig17 = fs.readFileSync(
      path.join(
        REPO_ROOT,
        'supabase',
        'migrations',
        '20261204000017_production_completeness_and_security_hardening.sql'
      ),
      'utf8'
    );

    expect(mig17).toContain('CREATE TABLE IF NOT EXISTS public.requirement_analyses');
    expect(mig17).toContain('ALTER TABLE public.requirement_analyses ENABLE ROW LEVEL SECURITY;');
    expect(mig17).toContain('CREATE TABLE IF NOT EXISTS public.file_metadata');
    expect(mig17).toContain('ALTER TABLE public.file_metadata ENABLE ROW LEVEL SECURITY;');
    expect(mig17).toContain('sync_worker_reputation_completed_jobs');
    expect(mig17).toContain('fn_protect_message_immutable_fields');
    expect(mig17).toContain('can_users_converse');
    expect(mig17).toContain('skavia_purge_expired_challenges_hourly');
  });

  it('wires push notifications across Edge Function, Supabase config, and pubspec.yaml', () => {
    const pushFn = fs.readFileSync(
      path.join(REPO_ROOT, 'supabase', 'functions', 'send-push-notification', 'index.ts'),
      'utf8'
    );
    expect(pushFn).toContain('FIREBASE_SERVICE_ACCOUNT_JSON');
    expect(pushFn).toContain('fcm_tokens');

    const configToml = fs.readFileSync(path.join(REPO_ROOT, 'supabase', 'config.toml'), 'utf8');
    expect(configToml).toContain('[functions.send-push-notification]');

    const pubspec = fs.readFileSync(path.join(REPO_ROOT, 'pubspec.yaml'), 'utf8');
    expect(pubspec).toContain('firebase_messaging:');
  });

  it('delivers all 20 clean UTF-8 Mermaid diagrams in docs/diagrams/', () => {
    const diagramsDir = path.join(REPO_ROOT, 'docs', 'diagrams');
    const files = fs.readdirSync(diagramsDir).filter((f) => f.endsWith('.mmd'));
    expect(files.length).toBeGreaterThanOrEqual(20);

    for (const file of files) {
      const content = fs.readFileSync(path.join(diagramsDir, file), 'utf8');
      expect(content.trim().length).toBeGreaterThan(80);
      expect(content).not.toContain('\uFFFD');
      expect(content.charCodeAt(0)).not.toBe(0xfeff);
      expect(content).toMatch(/^(flowchart|sequenceDiagram|erDiagram|classDiagram|graph)\b/m);
    }
  });

  it('eliminates 90/10 contradiction, unverified SKAVIA Technologies Ltd. legal claims, and 16524 fallback in public-website copy', () => {
    const publicDir = path.join(ADMIN_WEB_ROOT, 'src', 'features', 'public-website');
    const walk = (dir: string): string[] => {
      const entries = fs.readdirSync(dir, { withFileTypes: true });
      return entries.flatMap((entry) => {
        const full = path.join(dir, entry.name);
        return entry.isDirectory() ? walk(full) : full.endsWith('.ts') || full.endsWith('.tsx') ? [full] : [];
      });
    };

    for (const filePath of walk(publicDir)) {
      const content = fs.readFileSync(filePath, 'utf8');
      expect(content).not.toMatch(/\b90\/10\b/);
      expect(content).not.toMatch(/90%\s*(direct|Specialist|payout|to verified)/i);
      expect(content).not.toContain('Play Protect');
      expect(content).not.toContain('VirusTotal');
      expect(content).not.toContain('+880 9612-SKAVIA');
    }

    const translations = fs.readFileSync(
      path.join(ADMIN_WEB_ROOT, 'src', 'lib', 'l10n', 'translations.ts'),
      'utf8'
    );
    expect(translations).not.toContain('SKAVIA Technologies Ltd.');
  });
});
