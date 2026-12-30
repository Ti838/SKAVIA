'use client';

import { useEffect, useRef } from 'react';
import { MessageSquare, RefreshCw, Send } from 'lucide-react';
import { formatDateTime } from '@/lib/formatters';
import { EmptyPanel, ErrorPanel, LoadingPanel } from '@/components/ui/StatePanels';
import { useMessages } from './use-messages';

export default function MessagesScreen() {
  const {
    canReply,
    conversations,
    listLoading,
    listError,
    selected,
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
    retryThread,
  } = useMessages();

  const bottom = useRef<HTMLDivElement>(null);
  const lastId = messages[messages.length - 1]?.messageId;
  useEffect(() => {
    bottom.current?.scrollIntoView({ block: 'nearest' });
  }, [lastId]);

  return (
    <div className="space-y-6">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div className="flex items-center gap-2.5">
          <MessageSquare className="h-5 w-5 text-[var(--brand-primary)]" />
          <div>
            <h1 className="font-heading text-3xl font-extrabold tracking-tight">Messages</h1>
            <p className="text-xs text-neutral-500 dark:text-neutral-400">
              Chats people started with &quot;Talk to SKAVIA Company&quot; in the app.
            </p>
          </div>
        </div>
        <button
          type="button"
          onClick={() => void loadList()}
          className="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-xl text-xs font-semibold border border-[var(--border-subtle)]"
        >
          <RefreshCw className="h-3.5 w-3.5" />
          Refresh
        </button>
      </div>

      {listError && <ErrorPanel message={listError} onRetry={() => void loadList()} />}

      {listLoading ? (
        <LoadingPanel label="Loading messages..." />
      ) : conversations.length === 0 ? (
        !listError && (
          <EmptyPanel
            title="No Messages"
            description="A conversation appears here when someone writes to SKAVIA Company from the app."
          />
        )
      ) : (
        <div className="grid grid-cols-1 lg:grid-cols-[320px_1fr] gap-4 items-start">
          <ul className="rounded-2xl border border-[var(--border-subtle)] bg-[var(--bg-surface)] divide-y divide-[var(--border-subtle)] max-h-[70vh] overflow-y-auto">
            {conversations.map((c) => (
              <li key={c.conversationId}>
                <button
                  type="button"
                  onClick={() => open(c.conversationId)}
                  aria-current={c.conversationId === selectedId}
                  className={`w-full text-left px-4 py-3 ${
                    c.conversationId === selectedId ? 'bg-[var(--bg-surface-subtle)]' : ''
                  }`}
                >
                  <span className="flex items-center justify-between gap-2">
                    <span className="truncate text-sm font-semibold">{c.name}</span>
                    {c.unreadCount > 0 && (
                      <span
                        aria-label={`${c.unreadCount} unread`}
                        className="shrink-0 rounded-full bg-[var(--brand-primary)] text-[var(--on-brand-primary)] px-2 py-0.5 text-[11px] font-bold"
                      >
                        {c.unreadCount}
                      </span>
                    )}
                  </span>
                  <span className="block truncate text-xs text-[var(--text-secondary)]">
                    {c.lastMessage ?? 'No messages yet'}
                  </span>
                  <span className="block text-[11px] text-[var(--text-muted)]">
                    {formatDateTime(c.lastMessageAt)}
                  </span>
                </button>
              </li>
            ))}
          </ul>

          <section className="min-w-0 space-y-3">
            {!selectedId ? (
              <EmptyPanel title="Select a Conversation" description="Open a conversation to read and reply." />
            ) : (
              <>
                {threadError && <ErrorPanel message={threadError} onRetry={retryThread} />}
                {threadLoading ? (
                  <LoadingPanel label="Loading conversation..." />
                ) : (
                  <div className="rounded-2xl border border-[var(--border-subtle)] bg-[var(--bg-surface)] p-4 space-y-3">
                    {selected && (
                      <p className="text-sm font-semibold">
                        {selected.name}
                        <span className="block text-xs font-normal text-[var(--text-muted)]">
                          Replies are sent as {selected.replyAs}
                        </span>
                      </p>
                    )}
                    <div className="max-h-[50vh] overflow-y-auto space-y-2">
                      {messages.length === 0 && !threadError && (
                        <p className="text-xs text-[var(--text-muted)]">No messages yet.</p>
                      )}
                      {messages.map((m) => (
                        <div key={m.messageId} className={`flex ${m.fromDesk ? 'justify-end' : 'justify-start'}`}>
                          <div
                            className={`max-w-[80%] rounded-2xl px-3 py-2 text-sm ${
                              m.fromDesk
                                ? 'bg-[var(--brand-primary)] text-[var(--on-brand-primary)]'
                                : 'bg-[var(--bg-surface-subtle)]'
                            }`}
                          >
                            <p className="whitespace-pre-wrap break-words">{m.text}</p>
                            {m.hasAttachment && (
                              <p className="text-xs italic">Attachment (open it in the app)</p>
                            )}
                            <p className="mt-1 text-[11px] opacity-70">{formatDateTime(m.createdAt)}</p>
                          </div>
                        </div>
                      ))}
                      <div ref={bottom} />
                    </div>

                    {sendError && <p role="alert" className="text-xs text-red-600 dark:text-red-400">{sendError}</p>}
                    {notice && <p role="status" className="text-xs text-amber-700 dark:text-amber-300">{notice}</p>}

                    {canReply && (
                      <form
                        onSubmit={(e) => {
                          e.preventDefault();
                          void send();
                        }}
                        className="flex items-end gap-2"
                      >
                        <textarea
                          value={draft}
                          onChange={(e) => setDraft(e.target.value)}
                          aria-label="Reply"
                          placeholder="Write a reply..."
                          rows={2}
                          maxLength={4000}
                          className="flex-1 min-w-0 rounded-2xl border border-[var(--border-subtle)] bg-[var(--bg-surface)] px-3 py-2 text-sm"
                        />
                        <button
                          type="submit"
                          disabled={sending || !draft.trim()}
                          className="inline-flex items-center gap-1.5 rounded-xl bg-[var(--brand-primary)] text-[var(--on-brand-primary)] px-3.5 py-2 text-xs font-semibold disabled:opacity-50"
                        >
                          <Send className="h-3.5 w-3.5" />
                          {sending ? 'Sending...' : 'Send'}
                        </button>
                      </form>
                    )}
                  </div>
                )}
              </>
            )}
          </section>
        </div>
      )}
    </div>
  );
}
