import type { DeskConversationDto, DeskMessageDto } from '@/lib/types/company-desk';
import type { StoreDbClient } from './base';

/**
 * The service role bypasses row security, so this file alone decides which chats
 * the portal can reach: only those the database marked as company desk chats
 * (`conversations.company_desk_user_id`, set by the "Talk to SKAVIA Company"
 * button and not writable by signed-in users). Which admin account holds the
 * chat does not matter. Every read and write below starts from
 * `deskConversations`, so no ordinary chat is ever reachable.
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
  participant_one: string;
  participant_two: string;
  company_desk_user_id: string | null;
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

interface Desk {
  row: ConversationRow;
  /** The company side of the chat; replies are sent as this account. */
  deskUserId: string;
  /** The person who pressed the button. */
  otherUserId: string;
}

const CONVERSATION_COLUMNS =
  'conversation_id, participant_one, participant_two, company_desk_user_id, last_message_at';
const MESSAGE_COLUMNS = 'message_id, sender_id, message_text, attachment_url, created_at';
type Result = PromiseLike<{ data: unknown; error: { message: string } | null }>;

async function rows<T>(query: Result): Promise<T[]> {
  const { data, error } = await query;
  if (error) throw new Error(`Failed reading company desk data: ${error.message}`);
  return (data ?? []) as T[];
}

function toMessage(row: MessageRow, otherUserId: string): DeskMessageDto {
  return {
    messageId: row.message_id,
    text: row.message_text,
    createdAt: row.created_at,
    // A chat moved to a new admin still holds the former admin's replies.
    fromDesk: row.sender_id !== otherUserId,
    hasAttachment: Boolean(row.attachment_url),
  };
}

/** The database keeps `last_message_at` low for older apps, so use the message. */
const activeAt = (row: ConversationRow) => row.messages?.[0]?.created_at ?? row.last_message_at;
export class CompanyDeskStore {
  constructor(private readonly db: StoreDbClient) {}

  async listConversations(): Promise<DeskConversationDto[]> {
    const visible = await this.deskConversations();
    if (visible.length === 0) return [];

    const ids = visible.map((v) => v.row.conversation_id);
    const [names, unread] = await Promise.all([
      this.names(visible),
      rows<{ conversation_id: string; sender_id: string }>(
        this.db
          .from('messages')
          .select('conversation_id, sender_id')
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
          (m) => m.conversation_id === v.row.conversation_id && m.sender_id === v.otherUserId
        ).length
      )
    );
  }

  async getThread(conversationId: string): Promise<DeskThread | null> {
    const [visible] = await this.deskConversations(conversationId);
    if (!visible) return null;

    const [names, latest] = await Promise.all([
      this.names([visible]),
      rows<MessageRow & { is_read: boolean }>(
        this.db
          .from('messages')
          .select(`${MESSAGE_COLUMNS}, is_read`)
          .eq('conversation_id', conversationId)
          .order('created_at', { ascending: false })
          .limit(200)
      ),
    ]);
    const unread = latest.filter((m) => !m.is_read && m.sender_id === visible.otherUserId).length;

    return {
      conversation: this.toConversation(visible, names, unread),
      deskUserId: visible.deskUserId,
      messages: latest.reverse().map((m) => toMessage(m, visible.otherUserId)),
    };
  }

  async markRead(conversationId: string): Promise<boolean> {
    const [visible] = await this.deskConversations(conversationId);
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
    const [visible] = await this.deskConversations(input.conversationId);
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
      message: toMessage(row, visible.otherUserId),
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
    v: Desk,
    names: Map<string, string>,
    unreadCount: number
  ): DeskConversationDto {
    const last = v.row.messages?.[0];
    return {
      conversationId: v.row.conversation_id,
      name: names.get(v.otherUserId) || 'SKAVIA Member',
      replyAs: names.get(v.deskUserId) || 'SKAVIA Company Desk',
      lastMessage: last ? last.message_text || (last.attachment_url ? 'Attachment' : null) : null,
      lastMessageAt: activeAt(v.row),
      unreadCount,
    };
  }

  private async names(visible: Desk[]): Promise<Map<string, string>> {
    const ids = Array.from(new Set(visible.flatMap((v) => [v.deskUserId, v.otherUserId])));
    const users = await rows<{ user_id: string; full_name: string | null }>(
      this.db.from('users').select('user_id, full_name').in('user_id', ids)
    );
    return new Map(users.map((u) => [u.user_id, u.full_name ?? '']));
  }

  private async deskConversations(conversationId?: string): Promise<Desk[]> {
    let query = this.db
      .from('conversations')
      .select(
        `${CONVERSATION_COLUMNS}, messages!messages_conversation_id_fkey(message_text, attachment_url, created_at)`
      )
      .not('company_desk_user_id', 'is', null);
    if (conversationId) query = query.eq('conversation_id', conversationId);
    const found = await rows<ConversationRow>(
      query
        .order('created_at', { referencedTable: 'messages', ascending: false })
        .limit(1000)
        .limit(1, { referencedTable: 'messages' })
    );

    return found
      .flatMap((row) => {
        const deskUserId = row.company_desk_user_id;
        if (deskUserId !== row.participant_one && deskUserId !== row.participant_two) return [];
        const otherUserId =
          deskUserId === row.participant_one ? row.participant_two : row.participant_one;
        return [{ row, deskUserId, otherUserId }];
      })
      .sort((a, b) => Date.parse(activeAt(b.row)) - Date.parse(activeAt(a.row)));
  }
}
