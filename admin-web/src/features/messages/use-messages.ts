'use client';

import { useCallback, useEffect, useRef, useState } from 'react';
import { AdminApiError, apiFetch } from '@/lib/api-client';
import type { DeskConversationDto, DeskMessageDto } from '@/lib/types/company-desk';
import { useAdminSession } from '@/components/shell/SessionProvider';

const POLL_MS = 15_000;

const messageOf = (err: unknown, fallback: string) =>
  err instanceof AdminApiError ? err.message : fallback;

/** What MessagesScreen knows and does; the screen itself only lays it out. */
export function useMessages() {
  const { session } = useAdminSession();
  const canReply = session.effectivePermissions.includes('complaint.manage');

  const [conversations, setConversations] = useState<DeskConversationDto[]>([]);
  const [listLoading, setListLoading] = useState(true);
  const [listError, setListError] = useState<string | null>(null);
  const [selectedId, setSelectedId] = useState<string | null>(null);
  const [messages, setMessages] = useState<DeskMessageDto[]>([]);
  const [threadLoading, setThreadLoading] = useState(false);
  const [threadError, setThreadError] = useState<string | null>(null);
  const [draft, setDraft] = useState('');
  const [sending, setSending] = useState(false);
  const [sendError, setSendError] = useState<string | null>(null);
  const [notice, setNotice] = useState<string | null>(null);
  // A slow answer for a chat that is no longer open must not be shown.
  const openId = useRef<string | null>(null);

  const loadList = useCallback(async () => {
    try {
      const res = await apiFetch<{ conversations: DeskConversationDto[] }>('/api/admin/messages');
      setConversations(res.conversations ?? []);
      setListError(null);
    } catch (err) {
      setListError(messageOf(err, 'Unable to load messages.'));
    } finally {
      setListLoading(false);
    }
  }, []);

  const loadThread = useCallback(async (id: string) => {
    try {
      const res = await apiFetch<{ conversation: DeskConversationDto; messages: DeskMessageDto[] }>(
        `/api/admin/messages/${id}`
      );
      if (openId.current !== id) return;
      setMessages(res.messages ?? []);
      setThreadError(null);
      if (res.conversation.unreadCount > 0) {
        await apiFetch(`/api/admin/messages/${id}`, { method: 'PATCH' });
        await loadList();
      }
    } catch (err) {
      if (openId.current === id) setThreadError(messageOf(err, 'Unable to load this conversation.'));
    } finally {
      if (openId.current === id) setThreadLoading(false);
    }
  }, [loadList]);

  useEffect(() => {
    void loadList();
    const timer = window.setInterval(() => {
      if (document.hidden) return;
      void loadList();
      if (openId.current) void loadThread(openId.current);
    }, POLL_MS);
    return () => window.clearInterval(timer);
  }, [loadList, loadThread]);

  function open(id: string) {
    if (openId.current === id) return;
    openId.current = id;
    setSelectedId(id);
    setMessages([]);
    setThreadLoading(true);
    setThreadError(null);
    setSendError(null);
    setNotice(null);
    setDraft('');
    void loadThread(id);
  }

  async function send() {
    const id = openId.current;
    const text = draft.trim();
    if (!id || !text || sending) return;
    setSending(true);
    setSendError(null);
    setNotice(null);
    try {
      const res = await apiFetch<{ message: DeskMessageDto; notified: boolean }>(
        `/api/admin/messages/${id}`,
        { method: 'POST', body: JSON.stringify({ text }) }
      );
      if (openId.current === id) {
        setMessages((prev) => [...prev, res.message]);
        setDraft('');
        if (!res.notified) setNotice('Reply saved, but the phone notification could not be sent.');
      }
      await loadList();
    } catch (err) {
      if (openId.current === id) setSendError(messageOf(err, 'Unable to send the reply.'));
    } finally {
      setSending(false);
    }
  }

  return {
    canReply,
    conversations,
    listLoading,
    listError,
    selected: conversations.find((c) => c.conversationId === selectedId) ?? null,
    selectedId,
    messages,
    threadLoading,
    threadError,
    draft,
    setDraft,
    sending,
    sendError,
    notice,
    open,
    send,
    loadList,
    retryThread: () => {
      if (!openId.current) return;
      setThreadLoading(true);
      void loadThread(openId.current);
    },
  };
}
