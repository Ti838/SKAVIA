import { SignJWT } from 'jose';
import { beforeEach, describe, expect, it } from 'vitest';
import { POST as signIn } from '@/app/api/admin/auth/session/route';
import { POST as stepUp } from '@/app/api/admin/auth/step-up/route';
import { POST as addPasskey } from '@/app/api/admin/auth/passkey/register-options/route';
import { setTestAdminRepository } from '@/server/db/store-factory';
import { InMemoryAdminRepository, TEST_IDS } from '../helpers/in-memory-store';

const SECRET = 'vitest-admin-session-secret-minimum-32-chars-ok';
const site = 'http://localhost:3001/api/admin/auth';

async function token(uid: string, email: string, claims: Record<string, unknown>) {
  const jwt = await new SignJWT({ email, auth_time: Math.floor(Date.now() / 1000), ...claims })
    .setProtectedHeader({ alg: 'HS256' })
    .setSubject(uid)
    .setIssuer('skavia-test-harness')
    .setAudience('skavia-113a3')
    .setIssuedAt()
    .setExpirationTime('10m')
    .sign(new TextEncoder().encode(SECRET));
  return `test-harness.${jwt}`;
}

const google = { sign_in_provider: 'google.com', email_verified: true };

describe('assigned admins entering with their registered Google account', () => {
  let repo: InMemoryAdminRepository;
  let admin: { id: string; email: string };

  beforeEach(async () => {
    process.env.SKAVIA_TEST_MODE = 'harness';
    process.env.ADMIN_SESSION_SECRET = SECRET;
    process.env.NEXT_PUBLIC_FIREBASE_PROJECT_ID = 'skavia-113a3';
    delete process.env.ADMIN_REQUIRE_MFA;
    repo = new InMemoryAdminRepository();
    setTestAdminRepository(repo);
    // Activating an invitation turns this on for every assigned admin.
    const resolve = repo.resolveAdminIdentity.bind(repo);
    repo.resolveAdminIdentity = async (userId) => {
      const found = await resolve(userId);
      return found && { ...found, mfaEnforced: true };
    };
    const identity = await repo.resolveAdminIdentity(TEST_IDS.users.companyAdmin);
    admin = { id: TEST_IDS.users.companyAdmin, email: identity!.user.email! };
  });

  async function enter(uid: string, email: string, claims: Record<string, unknown>) {
    const res = await signIn(
      new Request(`${site}/session`, {
        method: 'POST',
        headers: { 'content-type': 'application/json' },
        body: JSON.stringify({ idToken: await token(uid, email, claims) }),
      })
    );
    return { res, body: await res.json(), cookie: (res.headers.get('set-cookie') ?? '').split(';')[0]! };
  }

  const post = (route: typeof stepUp, path: string, cookie: string, body: unknown) =>
    route(
      new Request(`${site}/${path}`, {
        method: 'POST',
        headers: { cookie, 'content-type': 'application/json' },
        body: JSON.stringify(body),
      })
    );

  it('lets them in without a code, whatever the letter case', async () => {
    const { res, body } = await enter(admin.id, admin.email.toUpperCase(), google);
    expect(res.status).toBe(200);
    expect(body.session.primaryRole).toBe('Company Admin');
    expect(body.session.stepUpExpiresAt).toBeNull();
  });

  it('still asks for a code after a plain password', async () => {
    const { res, body } = await enter(admin.id, admin.email, { sign_in_provider: 'password' });
    expect(res.status).toBe(403);
    expect(body.error.code).toBe('MFA_REQUIRED');
  });

  it('refuses another address and one Google did not confirm', async () => {
    expect((await enter(admin.id, 'someone@gmail.com', google)).res.status).toBe(403);
    expect(
      (await enter(admin.id, admin.email, { ...google, email_verified: false })).res.status
    ).toBe(403);
  });

  it('refuses a Google account nobody invited, and says what to do', async () => {
    const { res, body } = await enter('stranger', 'stranger@gmail.com', google);
    expect(res.status).toBe(403);
    expect(body.error.message).toContain('stranger@gmail.com is not registered');
  });

  it('changes nothing for the owner', async () => {
    const { res, body } = await enter(TEST_IDS.users.superAdmin, 'superadmin@skavia.com', google);
    expect(res.status).toBe(403);
    expect(body.error.code).toBe('MFA_REQUIRED');
  });

  it('does not open money and account actions by itself', async () => {
    const { cookie } = await enter(admin.id, admin.email, google);
    const res = await post(stepUp, 'step-up', cookie, {
      idToken: await token(admin.id, admin.email, google),
    });
    expect(res.status).toBe(403);
    expect((await res.json()).error.code).toBe('MFA_REQUIRED');
  });

  it('lets them set up their first passkey, only just after signing in', async () => {
    const { cookie, body } = await enter(admin.id, admin.email, google);
    expect((await post(addPasskey, 'passkey/register-options', cookie, {})).status).toBe(200);

    const session = (await repo.getAdminSession(body.session.sessionId))!;
    session.created_at = new Date(Date.now() - 11 * 60 * 1000).toISOString();
    repo.getAdminSession = async () => session;
    const late = await post(addPasskey, 'passkey/register-options', cookie, {});
    expect(late.status).toBe(401);
    expect((await late.json()).error.code).toBe('STEP_UP_REQUIRED');
  });
});
