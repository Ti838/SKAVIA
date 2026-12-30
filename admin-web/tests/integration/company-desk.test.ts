import { beforeEach, describe, expect, it } from 'vitest';
import { SignJWT } from 'jose';
import { setTestAdminRepository } from '@/server/db/store-factory';
import { InMemoryAdminRepository, TEST_IDS } from '../helpers/in-memory-store';

import { POST as loginExchange } from '@/app/api/admin/auth/session/route';
import { GET as listRoute } from '@/app/api/admin/messages/route';
import { GET as threadRoute, PATCH as readRoute, POST as replyRoute } from '@/app/api/admin/messages/[id]/route';

const TEST_SECRET = 'vitest-admin-session-secret-minimum-32-chars-ok';
const BASE = 'http://localhost:3001/api/admin/messages';

const SUPER = TEST_IDS.users.superAdmin;
const COMPANY = TEST_IDS.users.companyAdmin;
const CLIENT = TEST_IDS.users.customerBusiness;
const OTHER_CLIENT = TEST_IDS.users.customerIndividual;
const SPECIALIST = TEST_IDS.users.workerTechUser;
const OTHER_ADMIN = 'admin-other-super';

const chat = (n: number) => `00000000-0000-4000-8000-00000000000${n}`;
const DESK = chat(1);
const DESK_SUPER = chat(2);
const PRIVATE = chat(3);
const PROJECT = chat(4);
const BOOKING = chat(5);
const ADMINS = chat(6);
const NON_PRIMARY = chat(7);
const WORKING = chat(8);
const OLD = chat(9);
const HIDDEN = [PRIVATE, PROJECT, BOOKING, ADMINS, NON_PRIMARY, WORKING, OLD];

const ROLE_SINCE = '2026-06-01T00:00:00.000Z';

function conversation(id: string, one: string, two: string, extra: Record<string, unknown> = {}) {
  return {
    conversation_id: id,
    participant_one: one,
    participant_two: two,
    project_id: null,
    service_request_id: null,
    last_message_at: '2026-12-01T10:00:00.000Z',
    ...extra,
  };
}

function message(id: string, conversationId: string, sender: string, text: string, at: string) {
  return {
    message_id: id,
    conversation_id: conversationId,
    sender_id: sender,
    message_text: text,
    attachment_url: null,
    is_read: false,
    created_at: at,
  };
}

function seed(repo: InMemoryAdminRepository) {
  const t = repo.deskDb.tables;
  t.roles = [
    { role_id: 'r-company', role_name: 'Company Admin' },
    { role_id: 'r-super', role_name: 'Super Admin' },
  ];
  t.user_roles = [
    { user_id: COMPANY, role_id: 'r-company', assigned_at: ROLE_SINCE },
    { user_id: SUPER, role_id: 'r-super', assigned_at: ROLE_SINCE },
    { user_id: OTHER_ADMIN, role_id: 'r-super', assigned_at: ROLE_SINCE },
  ];
  t.admin_profiles = [
    { user_id: SUPER, is_primary_super_admin: true },
    { user_id: OTHER_ADMIN, is_primary_super_admin: false },
  ];
  t.users = [
    { user_id: COMPANY, full_name: 'Nadia' },
    { user_id: SUPER, full_name: 'Tariq' },
    { user_id: CLIENT, full_name: 'Business Client' },
    { user_id: OTHER_CLIENT, full_name: 'Second Client' },
  ];
  t.conversations = [
    conversation(DESK, CLIENT, COMPANY),
    conversation(DESK_SUPER, OTHER_CLIENT, SUPER),
    conversation(PRIVATE, CLIENT, SPECIALIST),
    conversation(PROJECT, CLIENT, COMPANY, { project_id: 'p1' }),
    conversation(BOOKING, OTHER_CLIENT, COMPANY, { service_request_id: 's1' }),
    conversation(ADMINS, COMPANY, SUPER),
    conversation(NON_PRIMARY, CLIENT, OTHER_ADMIN),
    // No booking id on the chat, but the two have a booking together.
    conversation(WORKING, SPECIALIST, COMPANY),
    conversation(OLD, SPECIALIST, SUPER, { last_message_at: '2026-01-01T00:00:00.000Z' }),
  ];
  t.worker_profiles = [{ worker_profile_id: 'wp1', user_id: SPECIALIST }];
  t.service_requests = [{ client_id: COMPANY, worker_profile_id: 'wp1' }];
  t.messages = [
    message('m0', DESK, CLIENT, 'from before the admin role', '2026-05-01T00:00:00.000Z'),
    message('m1', DESK, CLIENT, 'We need a team', '2026-12-01T10:00:00.000Z'),
    ...HIDDEN.map((id, i) => message(`h${i}`, id, CLIENT, 'secret', '2026-12-01T10:00:00.000Z')),
  ];
}

async function login(userId: string) {
  const jwt = await new SignJWT({
    email: 'admin@skavia.com.bd',
    auth_time: Math.floor(Date.now() / 1000),
    mfa_method: 'totp',
  })
    .setProtectedHeader({ alg: 'HS256' })
    .setSubject(userId)
    .setIssuer('skavia-test-harness')
    .setAudience('skavia-113a3')
    .setIssuedAt()
    .setExpirationTime('10m')
    .sign(new TextEncoder().encode(TEST_SECRET));
  const res = await loginExchange(
    new Request('http://localhost:3001/api/admin/auth/session', {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({ idToken: `test-harness.${jwt}`, deviceLabel: 'Desk Test' }),
    })
  );
  expect(res.status).toBe(200);
  return (res.headers.get('set-cookie') || '').split(';')[0] || '';
}

const ctx = (id: string) => ({ params: Promise.resolve({ id }) });
const list = (cookie: string) => listRoute(new Request(BASE, { headers: { cookie } }));
const read = (cookie: string, id: string) =>
  threadRoute(new Request(`${BASE}/${id}`, { headers: { cookie } }), ctx(id));
const markRead = (cookie: string, id: string) =>
  readRoute(new Request(`${BASE}/${id}`, { method: 'PATCH', headers: { cookie } }), ctx(id));
const reply = (cookie: string, id: string, text = 'Happy to help') =>
  replyRoute(
    new Request(`${BASE}/${id}`, {
      method: 'POST',
      headers: { 'content-type': 'application/json', cookie },
      body: JSON.stringify({ text }),
    }),
    ctx(id)
  );

describe('company desk messages', () => {
  let repo: InMemoryAdminRepository;

  beforeEach(() => {
    process.env.SKAVIA_TEST_MODE = 'harness';
    process.env.ADMIN_SESSION_SECRET = TEST_SECRET;
    process.env.NEXT_PUBLIC_FIREBASE_PROJECT_ID = 'skavia-113a3';
    repo = new InMemoryAdminRepository();
    seed(repo);
    setTestAdminRepository(repo);
  });

  const texts = () => repo.deskDb.table('messages').map((m) => m.message_text);

  it('lists only company desk conversations', async () => {
    for (const userId of [SUPER, COMPANY]) {
      const res = await list(await login(userId));
      expect(res.status).toBe(200);
      const { conversations } = await res.json();
      expect(conversations.map((c: { conversationId: string }) => c.conversationId).sort()).toEqual([
        DESK,
        DESK_SUPER,
      ]);
    }
  });

  it('shows name, last message and unread count, and hides older history', async () => {
    const cookie = await login(COMPANY);
    const { conversations } = await (await list(cookie)).json();
    expect(conversations.find((c: { conversationId: string }) => c.conversationId === DESK)).toMatchObject({
      name: 'Business Client',
      replyAs: 'Nadia',
      lastMessage: 'We need a team',
      unreadCount: 1,
    });
    const thread = await (await read(cookie, DESK)).json();
    expect(thread.messages.map((m: { text: string }) => m.text)).toEqual(['We need a team']);
    expect(JSON.stringify(thread)).not.toContain(CLIENT);
  });

  it('refuses to read, mark or reply to any other conversation', async () => {
    const cookie = await login(SUPER);
    for (const id of HIDDEN) {
      expect((await read(cookie, id)).status, id).toBe(404);
      expect((await markRead(cookie, id)).status, id).toBe(404);
      expect((await reply(cookie, id)).status, id).toBe(404);
    }
    expect(texts()).not.toContain('Happy to help');
    expect(repo.deskDb.table('messages').filter((m) => m.is_read)).toHaveLength(0);
    expect(repo.auditLogs.some((l) => l.action === 'company_desk.reply')).toBe(false);
  });

  it('hides chats of a pair linked by a bid or a project team', async () => {
    const t = repo.deskDb.tables;
    t.service_requests = [];
    const cookie = await login(COMPANY);
    expect((await read(cookie, WORKING)).status).toBe(200);

    t.requirements = [{ requirement_id: 'rq', submitted_by: COMPANY }];
    t.post_bids = [{ requirement_id: 'rq', worker_profile_id: 'wp1' }];
    expect((await read(cookie, WORKING)).status).toBe(404);

    t.post_bids = [];
    t.projects = [{ project_id: 'p', client_id: COMPANY }];
    t.teams = [{ team_id: 't', project_id: 'p' }];
    t.team_members = [{ team_id: 't', worker_profile_id: 'wp1' }];
    expect((await read(cookie, WORKING)).status).toBe(404);
  });

  it('refuses a Branch Manager and a signed-out caller', async () => {
    const cookie = await login(TEST_IDS.users.branchManagerTech);
    for (const res of [await list(cookie), await read(cookie, DESK), await markRead(cookie, DESK), await reply(cookie, DESK)]) {
      expect(res.status).toBe(403);
    }
    expect((await list('')).status).toBe(401);
    expect(texts()).not.toContain('Happy to help');
  });

  it('sends as the desk account, records the real author and notifies the user', async () => {
    const res = await reply(await login(SUPER), DESK);
    expect(res.status).toBe(200);
    expect((await res.json()).notified).toBe(true);

    const sent = repo.deskDb.table('messages').find((m) => m.message_text === 'Happy to help')!;
    expect(sent).toMatchObject({ sender_id: COMPANY, conversation_id: DESK, is_read: false });
    const audit = repo.auditLogs.find((l) => l.action === 'company_desk.reply')!;
    expect(audit.user_id).toBe(SUPER);
    expect(audit.details).toMatchObject({ message_id: sent.message_id, sent_as: COMPANY });
    expect(JSON.stringify(audit.details)).not.toContain('Happy to help');
    expect(repo.deskDb.pushed).toEqual([
      expect.objectContaining({ userId: CLIENT, category: 'chat_message', body: 'Happy to help' }),
    ]);
  });

  it('stores a notification row when the push call fails', async () => {
    repo.deskDb.pushFails = true;
    const res = await reply(await login(COMPANY), DESK);
    expect((await res.json()).notified).toBe(true);
    expect(repo.deskDb.table('notifications')).toEqual([
      expect.objectContaining({ user_id: CLIENT, type: 'chat_message', reference_id: DESK }),
    ]);
  });

  it('keeps a reply after a message stamped in the future by the phone', async () => {
    const future = new Date(Date.now() + 6 * 3_600_000).toISOString();
    repo.deskDb.table('messages').push(message('m2', DESK, CLIENT, 'later', future));
    const res = await reply(await login(COMPANY), DESK);
    expect(Date.parse((await res.json()).message.createdAt)).toBeGreaterThan(Date.parse(future));
  });

  it('does not send past a block or send an empty reply', async () => {
    const cookie = await login(COMPANY);
    expect((await reply(cookie, DESK, '   ')).status).toBe(400);
    repo.deskDb.tables.user_blocks = [{ blocker_id: CLIENT, blocked_id: COMPANY }];
    expect((await reply(cookie, DESK)).status).toBe(409);
    expect(texts()).not.toContain('Happy to help');
  });

  it('marks only the other person’s messages as read', async () => {
    const cookie = await login(COMPANY);
    expect((await markRead(cookie, DESK)).status).toBe(200);
    const read_ = repo.deskDb.table('messages').filter((m) => m.is_read);
    expect(read_.every((m) => m.conversation_id === DESK && m.sender_id === CLIENT)).toBe(true);
    expect(read_.length).toBeGreaterThan(0);
  });
});
