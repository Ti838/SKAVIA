import { execFileSync } from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';
import { describe, expect, it } from 'vitest';
import { PERMISSION_KEYS } from '@/lib/contracts';

const ROOT = path.resolve(__dirname, '../../..');
const read = (file: string) => fs.readFileSync(path.join(ROOT, file), 'utf8');
const markdown = execFileSync('git', ['ls-files', '-co', '--exclude-standard', '*.md'], { cwd: ROOT, encoding: 'utf8' })
  .trim()
  .split(/\r?\n/)
  .filter((file) => fs.existsSync(path.join(ROOT, file)));

function routeFiles(dir: string): string[] {
  return fs.readdirSync(dir, { withFileTypes: true }).flatMap((entry) => {
    const full = path.join(dir, entry.name);
    if (entry.isDirectory()) return routeFiles(full);
    return entry.name === 'route.ts' ? [full] : [];
  });
}

describe('documentation matches the repository', () => {
  it('has no broken links between files', () => {
    const broken: string[] = [];
    for (const file of markdown) {
      const text = read(file).replace(/```[\s\S]*?```/g, '');
      for (const match of text.matchAll(/\]\(([^)\s]+)\)|<img src="([^"]+)"/g)) {
        const target = (match[1] ?? match[2] ?? '').split('#')[0] ?? '';
        if (!target || /^(https?:|mailto:)/.test(target)) continue;
        if (!fs.existsSync(path.resolve(ROOT, path.dirname(file), decodeURIComponent(target)))) broken.push(`${file} -> ${target}`);
      }
    }
    expect(broken).toEqual([]);
  });

  it('lists every migration, API route and admin permission', () => {
    const migrations = read('docs/database/migrations.md');
    for (const file of fs.readdirSync(path.join(ROOT, 'supabase/migrations'))) expect(migrations).toContain(file.slice(0, 14));

    const api = read('docs/api/api-reference.md');
    const app = path.join(ROOT, 'admin-web/src/app');
    for (const file of routeFiles(path.join(app, 'api'))) {
      const route = path.relative(app, path.dirname(file)).split(path.sep).join('/');
      expect(api).toContain(`\`/${route}\``);
    }

    const permissions = read('docs/authorization/roles-and-permissions.md');
    for (const key of PERMISSION_KEYS) expect(permissions).toContain(`\`${key}\``);
  });

  it('documents every server variable in the environment template', () => {
    const template = read('admin-web/.env.example');
    const guide = read('docs/getting-started/environment-variables.md');
    for (const name of ['SUPABASE_SERVICE_ROLE_KEY', 'ADMIN_SESSION_SECRET', 'PRIMARY_SUPER_ADMIN_UID', 'SSLCOMMERZ_STORE_ID']) {
      expect(template).toMatch(new RegExp(`^${name}=`, 'm'));
      expect(guide).toContain(name);
    }
  });
});
