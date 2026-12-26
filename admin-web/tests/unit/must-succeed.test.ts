import { readdirSync, readFileSync } from 'node:fs';
import path from 'node:path';
import { describe, expect, it } from 'vitest';
import { mustSucceed, userStatusFor } from '../../src/server/db/must-succeed';

const repoRoot = path.resolve(__dirname, '../../..');

describe('writes that must not fail quietly', () => {
  it('throws with the reason when the database refuses a write', async () => {
    const refused = Promise.resolve({ error: { message: 'violates check constraint' } });
    await expect(mustSucceed(refused, 'Could not suspend the account')).rejects.toThrow(
      'Could not suspend the account: violates check constraint'
    );
  });

  it('returns the result when the write works', async () => {
    const result = { error: null, data: [1] };
    await expect(mustSucceed(Promise.resolve(result), 'x')).resolves.toBe(result);
  });

  it('only uses account statuses the users table accepts', () => {
    const migrations = path.join(repoRoot, 'supabase/migrations');
    const file = readdirSync(migrations).find((f) => f.includes('identity_roles_and_sessions'))!;
    const allowed = readFileSync(path.join(migrations, file), 'utf8').match(
      /status VARCHAR\(30\)[^\n]*CHECK \(status IN \(([^)]*)\)/
    )![1];
    for (const state of ['active', 'suspended', 'deactivated']) {
      expect(allowed).toContain(`'${userStatusFor(state)}'`);
    }
    const stores = path.join(repoRoot, 'admin-web/src/server/db/stores');
    for (const store of readdirSync(stores)) {
      expect(readFileSync(path.join(stores, store), 'utf8')).not.toContain("'Deactivated'");
    }
  });
});
