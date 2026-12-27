import fs from 'node:fs';
import path from 'node:path';
import { describe, expect, it } from 'vitest';

const ROOT = path.resolve(__dirname, '../../..');

describe('speed and joins', () => {
  it('runs the server next to the database', () => {
    const config = JSON.parse(fs.readFileSync(path.join(ROOT, 'admin-web/vercel.json'), 'utf8')) as { regions: string[] };
    expect(config.regions).toEqual(['hnd1']);
  });

  it('gives saved_workers its own key so it is not a second link between workers and users', () => {
    const sql = fs.readFileSync(path.join(ROOT, 'supabase/migrations/20261228000002_one_link_between_workers_and_users.sql'), 'utf8');
    expect(sql).toContain('PRIMARY KEY (saved_worker_id)');
    expect(sql).toContain('UNIQUE (user_id, worker_profile_id)');
  });
});
