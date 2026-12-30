import type { DeskConversationDto, DeskMessageDto } from '@/lib/types/company-desk';
import type { StoreDbClient } from './base';

/**
 * The service role bypasses row security, so this file alone decides which chats
 * the portal can reach. A company desk conversation:
 *  - has no project and no booking,
 *  - has exactly one desk account in it (a Company Admin or the primary Super Admin),
 *  - is not between a customer and a specialist who work together,
 *  - and only its messages from after that account became a desk account are read.
 * Every read and write below starts from `visibleConversations`.
 */

export interface DeskThread {
  conversation: DeskConversationDto;
  deskUserId: string;
  messages: DeskMessageDto[];
}

export type DeskReplyResult =
  | { status: 'sent'; message: DeskMessageDto; notified: boolean }
  | { status: 'blocked' }
  | { status: 'not_found' };

interface ConversationRow {
  conversation_id: string;
  project_id: string | null;
  service_request_id: string | null;
  participant_one: string;
  participant_two: string;
  last_message_at: string;
  messages?: Array<{ message_text: string | null; attachment_url: string | null; created_at: string }>;
}

interface MessageRow {
  message_id: string;
  sender_id: string;
  message_text: string;
  attachment_url: string | null;
  created_at: string;
}

interface Visible {
  row: ConversationRow;
  deskUserId: string;
  otherUserId: string;
  /** Messages older than this are from before the desk role and stay private. */
  since: string;
}

const CONVERSATION_COLUMNS =
  'conversation_id, project_id, service_request_id, participant_one, participant_two, last_message_at';
const MESSAGE_COLUMNS = 'message_id, sender_id, message_text, attachment_url, created_at';

type Result = PromiseLike<{ data: unknown; error: { message: string } | null }>;

async function rows<T>(query: Result): Promise<T[]> {
  const { data, error } = await query;
  if (error) throw new Error(`Failed reading company desk data: ${error.message}`);
  return (data ?? []) as T[];
}

const pairKey = (a: string, b: string) => [a, b].sort().join('|');

function toMessage(row: MessageRow, deskUserId: string): DeskMessageDto {
  return {
    messageId: row.message_id,
    text: row.message_text,
    createdAt: row.created_at,
    fromDesk: row.sender_id === deskUserId,
    hasAttachment: Boolean(row.attachment_url),
  };
}

export class CompanyDeskStore {
  constructor(private readonly db: StoreDbClient) {}

  async listConversations(): Promise<DeskConversationDto[]> {
    const visible = await this.visibleConversations();
    if (visible.length === 0) return [];

    const ids = visible.map((v) => v.row.conversation_id);
    const [names, unread] = await Promise.all([
      this.names(visible),
      rows<{ conversation_id: string; sender_id: string; created_at: string }>(
        this.db
          .from('messages')
          .select('conversation_id, sender_id, created_at')
          .in('conversation_id', ids)
          .eq('is_read', false)
          .order('created_at', { ascending: false })
          .limit(1000)
      ),
    ]);

    return visible.map((v) =>
      this.toConversation(
        v,
        names,
        unread.filter(
          (m) =>
            m.conversation_id === v.row.conversation_id &&
            m.sender_id === v.otherUserId &&
            Date.parse(m.created_at) >= Date.parse(v.since)
        ).length
      )
    );
  }

  async getThread(conversationId: string): Promise<DeskThread | null> {
    const [visible] = await this.visibleConversations(conversationId);
    if (!visible) return null;

    const [names, latest] = await Promise.all([
      this.names([visible]),
      rows<MessageRow & { is_read: boolean }>(
        this.db
          .from('messages')
          .select(`${MESSAGE_COLUMNS}, is_read`)
          .eq('conversation_id', conversationId)
          .gte('created_at', visible.since)
          .order('created_at', { ascending: false })
          .limit(200)
      ),
    ]);
    const unread = latest.filter((m) => !m.is_read && m.sender_id === visible.otherUserId).length;

    return {
      conversation: this.toConversation(visible, names, unread),
      deskUserId: visible.deskUserId,
      messages: latest.reverse().map((m) => toMessage(m, visible.deskUserId)),
    };
  }

  async markRead(conversationId: string): Promise<boolean> {
    const [visible] = await this.visibleConversations(conversationId);
    if (!visible) return false;
    const { error } = await this.db
      .from('messages')
      .update({ is_read: true })
      .eq('conversation_id', conversationId)
      .eq('sender_id', visible.otherUserId)
      .eq('is_read', false);
    if (error) throw new Error(`Failed marking messages read: ${error.message}`);
    return true;
  }

  async sendReply(input: {
    conversationId: string;
    messageId: string;
    text: string;
  }): Promise<DeskReplyResult> {
    const [visible] = await this.visibleConversations(input.conversationId);
    if (!visible) return { status: 'not_found' };

    // The app's "blocked" rule is a row policy, which the service role skips.
    const pair = [visible.deskUserId, visible.otherUserId];
    const blocks = await rows<{ blocker_id: string }>(
      this.db.from('user_blocks').select('blocker_id').in('blocker_id', pair).in('blocked_id', pair)
    );
    if (blocks.length > 0) return { status: 'blocked' };

    // The app stamps its messages with the phone's local time and no zone, so the
    // newest one can be "in the future". A reply must still be listed after it.
    const [newest] = await rows<{ created_at: string }>(
      this.db
        .from('messages')
        .select('created_at')
        .eq('conversation_id', input.conversationId)
        .order('created_at', { ascending: false })
        .limit(1)
    );
    const createdAt = new Date(
      Math.max(Date.now(), newest ? Date.parse(newest.created_at) + 1 : 0)
    ).toISOString();

    const row: MessageRow = {
      message_id: input.messageId,
      sender_id: visible.deskUserId,
      message_text: input.text,
      attachment_url: null,
      created_at: createdAt,
    };
    const { error } = await this.db
      .from('messages')
      .insert({ ...row, conversation_id: input.conversationId, is_read: false });
    if (error) throw new Error(`Failed sending the reply: ${error.message}`);

    // Only affects ordering, and the reply is already stored: a failure here must
    // not make the admin send it twice.
    await this.db
      .from('conversations')
      .update({ last_message_at: createdAt })
      .eq('conversation_id', input.conversationId);

    return {
      status: 'sent',
      message: toMessage(row, visible.deskUserId),
      notified: await this.notify(visible.otherUserId, input.conversationId, input.text),
    };
  }

  /** The same push the app sends for a chat message. */
  private async notify(userId: string, conversationId: string, text: string): Promise<boolean> {
    try {
      const { error } = await this.db.functions.invoke('send-push-notification', {
        body: {
          userId,
          title: 'New Message',
          body: text,
          category: 'chat_message',
          actionRoute: '/chat-list',
        },
      });
      if (!error) return true;
    } catch {
      // Fall through to the database notification.
    }
    // A notification row is pushed by the database itself.
    try {
      const { error } = await this.db.from('notifications').insert({
        user_id: userId,
        title: 'New Message',
        body: text.slice(0, 500),
        type: 'chat_message',
        reference_id: conversationId,
      });
      return !error;
    } catch {
      return false;
    }
  }

  private toConversation(
    v: Visible,
    names: Map<string, string>,
    unreadCount: number
  ): DeskConversationDto {
    const last = v.row.messages?.[0];
    const lastVisible = last && Date.parse(last.created_at) >= Date.parse(v.since) ? last : null;
    return {
      conversationId: v.row.conversation_id,
      name: names.get(v.otherUserId) || 'SKAVIA Member',
      replyAs: names.get(v.deskUserId) || 'SKAVIA Company Desk',
      lastMessage: lastVisible
        ? lastVisible.message_text || (lastVisible.attachment_url ? 'Attachment' : null)
        : null,
      lastMessageAt: v.row.last_message_at,
      unreadCount,
    };
  }

  private async names(visible: Visible[]): Promise<Map<string, string>> {
    const ids = Array.from(new Set(visible.flatMap((v) => [v.deskUserId, v.otherUserId])));
    const users = await rows<{ user_id: string; full_name: string | null }>(
      this.db.from('users').select('user_id, full_name').in('user_id', ids)
    );
    return new Map(users.map((u) => [u.user_id, u.full_name ?? '']));
  }

  /** Desk account id to the time it got that role. */
  private async deskAccounts(): Promise<Map<string, string>> {
    const [roles, primary] = await Promise.all([
      rows<{ role_id: string; role_name: string }>(
        this.db.from('roles').select('role_id, role_name').in('role_name', ['Company Admin', 'Super Admin'])
      ),
      rows<{ user_id: string }>(
        this.db.from('admin_profiles').select('user_id').eq('is_primary_super_admin', true)
      ),
    ]);
    const primaryIds = new Set(primary.map((p) => p.user_id));
    const roleName = new Map(roles.map((r) => [r.role_id, r.role_name]));
    const assignments = await rows<{ user_id: string; role_id: string; assigned_at: string }>(
      this.db
        .from('user_roles')
        .select('user_id, role_id, assigned_at')
        .in('role_id', Array.from(roleName.keys()))
    );

    const accounts = new Map<string, string>();
    for (const a of assignments) {
      // Other Super Admins are not desk accounts.
      if (roleName.get(a.role_id) !== 'Company Admin' && !primaryIds.has(a.user_id)) continue;
      const known = accounts.get(a.user_id);
      if (!known || Date.parse(a.assigned_at) < Date.parse(known)) {
        accounts.set(a.user_id, a.assigned_at);
      }
    }
    return accounts;
  }

  private async visibleConversations(conversationId?: string): Promise<Visible[]> {
    const desk = await this.deskAccounts();
    if (desk.size === 0) return [];
    const deskIds = Array.from(desk.keys());

    const query = (side: 'participant_one' | 'participant_two') => {
      let q = this.db
        .from('conversations')
        .select(
          `${CONVERSATION_COLUMNS}, messages!messages_conversation_id_fkey(message_text, attachment_url, created_at)`
        )
        .is('project_id', null)
        .is('service_request_id', null)
        .in(side, deskIds);
      if (conversationId) q = q.eq('conversation_id', conversationId);
      return rows<ConversationRow>(
        q
          .order('last_message_at', { ascending: false })
          .order('created_at', { referencedTable: 'messages', ascending: false })
          .limit(100)
          .limit(1, { referencedTable: 'messages' })
      );
    };
    const [first, second] = await Promise.all([query('participant_one'), query('participant_two')]);

    const found = new Map<string, Visible>();
    for (const row of [...first, ...second]) {
      const one = desk.has(row.participant_one);
      // Two desk accounts talking to each other is private between them.
      if (row.project_id || row.service_request_id || one === desk.has(row.participant_two)) continue;
      const deskUserId = one ? row.participant_one : row.participant_two;
      const since = desk.get(deskUserId)!;
      if (Date.parse(row.last_message_at) < Date.parse(since)) continue;
      found.set(row.conversation_id, {
        row,
        deskUserId,
        otherUserId: one ? row.participant_two : row.participant_one,
        since,
      });
    }

    const working = await this.workingPairs(Array.from(found.values()));
    return Array.from(found.values())
      .filter((v) => !working.has(pairKey(v.deskUserId, v.otherUserId)))
      .sort((a, b) => Date.parse(b.row.last_message_at) - Date.parse(a.row.last_message_at));
  }

  /**
   * Pairs who deal with each other as customer and specialist (booking, bid,
   * match or project team). A desk account that also uses the marketplace must
   * not expose those chats to other admins.
   */
  private async workingPairs(candidates: Visible[]): Promise<Set<string>> {
    const pairs = new Set<string>();
    if (candidates.length === 0) return pairs;
    const ids = Array.from(new Set(candidates.flatMap((v) => [v.deskUserId, v.otherUserId])));

    const profiles = await rows<{ worker_profile_id: string; user_id: string }>(
      this.db.from('worker_profiles').select('worker_profile_id, user_id').in('user_id', ids)
    );
    if (profiles.length === 0) return pairs;
    const owner = new Map(profiles.map((p) => [p.worker_profile_id, p.user_id]));
    const profileIds = Array.from(owner.keys());
    const add = (customer: string | undefined, profileId: string) => {
      const specialist = owner.get(profileId);
      if (customer && specialist) pairs.add(pairKey(customer, specialist));
    };

    const [bookings, requirements, projects] = await Promise.all([
      rows<{ client_id: string; worker_profile_id: string }>(
        this.db
          .from('service_requests')
          .select('client_id, worker_profile_id')
          .in('client_id', ids)
          .in('worker_profile_id', profileIds)
      ),
      rows<{ requirement_id: string; submitted_by: string }>(
        this.db.from('requirements').select('requirement_id, submitted_by').in('submitted_by', ids)
      ),
      rows<{ project_id: string; client_id: string }>(
        this.db.from('projects').select('project_id, client_id').in('client_id', ids)
      ),
    ]);
    for (const b of bookings) add(b.client_id, b.worker_profile_id);

    if (requirements.length > 0) {
      const customer = new Map(requirements.map((r) => [r.requirement_id, r.submitted_by]));
      for (const table of ['post_bids', 'match_results']) {
        const offers = await rows<{ requirement_id: string; worker_profile_id: string }>(
          this.db
            .from(table)
            .select('requirement_id, worker_profile_id')
            .in('requirement_id', Array.from(customer.keys()))
            .in('worker_profile_id', profileIds)
        );
        for (const o of offers) add(customer.get(o.requirement_id), o.worker_profile_id);
      }
    }

    if (projects.length > 0) {
      const customer = new Map(projects.map((p) => [p.project_id, p.client_id]));
      const teams = await rows<{ team_id: string; project_id: string }>(
        this.db.from('teams').select('team_id, project_id').in('project_id', Array.from(customer.keys()))
      );
      if (teams.length > 0) {
        const project = new Map(teams.map((t) => [t.team_id, t.project_id]));
        const members = await rows<{ team_id: string; worker_profile_id: string }>(
          this.db
            .from('team_members')
            .select('team_id, worker_profile_id')
            .in('team_id', Array.from(project.keys()))
            .in('worker_profile_id', profileIds)
        );
        for (const m of members) {
          add(customer.get(project.get(m.team_id) ?? ''), m.worker_profile_id);
        }
      }
    }
    return pairs;
  }
}
