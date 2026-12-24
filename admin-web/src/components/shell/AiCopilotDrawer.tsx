'use client';

import { useEffect, useMemo, useRef, useState } from 'react';
import {
  Check,
  ChevronDown,
  ChevronRight,
  Copy,
  Edit3,
  MessageSquarePlus,
  RotateCcw,
  Search,
  Send,
  Sparkles,
  Square,
  Trash2,
  Wrench,
  X,
} from 'lucide-react';
import { useAdminSession } from './SessionProvider';

interface ToolEvent {
  tool: string;
  status: 'completed' | 'skipped' | 'failed';
  summary: string;
  timestamp: string;
}

interface ChatMessage {
  id: string;
  role: 'user' | 'assistant';
  content: string;
  createdAt: string;
  provider?: string;
  error?: boolean;
  toolTimeline?: ToolEvent[];
}

interface ConversationThread {
  id: string;
  title: string;
  updatedAt: string;
  messages: ChatMessage[];
}

const STORAGE_KEY = 'skavia_admin_ai_conversations_v1';

function createEmptyThread(): ConversationThread {
  return {
    id: `conv-${Date.now()}`,
    title: 'New Admin Session',
    updatedAt: new Date().toISOString(),
    messages: [],
  };
}

export function AiCopilotDrawer({
  open,
  onClose,
}: {
  open: boolean;
  onClose: () => void;
}) {
  const { session, selectedBranchId } = useAdminSession();
  const [threads, setThreads] = useState<ConversationThread[]>([]);
  const [activeId, setActiveId] = useState<string>('');
  const [searchQuery, setSearchQuery] = useState('');
  const [input, setInput] = useState('');
  const [generating, setGenerating] = useState(false);
  const [copiedId, setCopiedId] = useState<string | null>(null);
  const [renamingId, setRenamingId] = useState<string | null>(null);
  const [renameText, setRenameText] = useState('');
  const [confirmDeleteId, setConfirmDeleteId] = useState<string | null>(null);
  const [expandedTools, setExpandedTools] = useState<Record<string, boolean>>({});
  const abortRef = useRef<AbortController | null>(null);
  const listEndRef = useRef<HTMLDivElement | null>(null);

  useEffect(() => {
    try {
      const raw = window.localStorage.getItem(`${STORAGE_KEY}_${session.userId}`);
      if (raw) {
        const parsed = JSON.parse(raw) as ConversationThread[];
        if (Array.isArray(parsed) && parsed.length > 0) {
          setThreads(parsed);
          setActiveId(parsed[0]!.id);
          return;
        }
      }
    } catch {}
    const initial = createEmptyThread();
    setThreads([initial]);
    setActiveId(initial.id);
  }, [session.userId]);

  useEffect(() => {
    if (threads.length === 0) return;
    try {
      window.localStorage.setItem(`${STORAGE_KEY}_${session.userId}`, JSON.stringify(threads.slice(0, 25)));
    } catch {}
  }, [threads, session.userId]);

  useEffect(() => {
    if (!open) return;
    const onKey = (e: KeyboardEvent) => {
      if (e.key === 'Escape') onClose();
    };
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  }, [open, onClose]);

  const activeThread = useMemo(
    () => threads.find((t) => t.id === activeId) ?? threads[0],
    [threads, activeId]
  );

  const filteredThreads = useMemo(() => {
    const q = searchQuery.trim().toLowerCase();
    if (!q) return threads;
    return threads.filter(
      (t) =>
        t.title.toLowerCase().includes(q) ||
        t.messages.some((m) => m.content.toLowerCase().includes(q))
    );
  }, [threads, searchQuery]);

  useEffect(() => {
    if (open) {
      listEndRef.current?.scrollIntoView({ behavior: 'smooth' });
    }
  }, [open, activeThread?.messages.length]);

  if (!open) return null;

  function handleNewChat() {
    const next = createEmptyThread();
    setThreads((prev) => [next, ...prev]);
    setActiveId(next.id);
    setConfirmDeleteId(null);
  }

  function handleStop() {
    abortRef.current?.abort();
    abortRef.current = null;
    setGenerating(false);
  }

  async function sendPrompt(rawPrompt: string) {
    const trimmed = rawPrompt.trim();
    if (!trimmed || generating || !activeThread) return;

    const userMsg: ChatMessage = {
      id: `m-${Date.now()}-u`,
      role: 'user',
      content: trimmed,
      createdAt: new Date().toISOString(),
    };

    const threadId = activeThread.id;
    const priorHistory = activeThread.messages
      .filter((m) => !m.error)
      .slice(-8)
      .map((m) => ({ role: m.role, content: m.content }));

    setThreads((prev) =>
      prev.map((t) =>
        t.id === threadId
          ? {
              ...t,
              title: t.messages.length === 0 ? trimmed.slice(0, 42) : t.title,
              updatedAt: new Date().toISOString(),
              messages: [...t.messages, userMsg],
            }
          : t
      )
    );
    setInput('');
    setGenerating(true);

    const controller = new AbortController();
    abortRef.current = controller;

    try {
      const res = await fetch('/api/admin/ai', {
        method: 'POST',
        credentials: 'include',
        headers: { 'Content-Type': 'application/json' },
        signal: controller.signal,
        body: JSON.stringify({
          prompt: trimmed,
          branchId: session.branchScoped ? undefined : selectedBranchId || undefined,
          history: priorHistory,
        }),
      });
      const data = (await res.json()) as {
        success?: boolean;
        reply?: string;
        error?: string;
        provider?: string;
        toolTimeline?: ToolEvent[];
      };

      const assistantMsg: ChatMessage =
        res.ok && data.reply
          ? {
              id: `m-${Date.now()}-a`,
              role: 'assistant',
              content: data.reply,
              createdAt: new Date().toISOString(),
              provider: data.provider,
              toolTimeline: data.toolTimeline,
            }
          : {
              id: `m-${Date.now()}-e`,
              role: 'assistant',
              content: data.error || `Request failed (HTTP ${res.status}).`,
              createdAt: new Date().toISOString(),
              error: true,
              toolTimeline: data.toolTimeline,
            };

      setThreads((prev) =>
        prev.map((t) =>
          t.id === threadId
            ? { ...t, updatedAt: new Date().toISOString(), messages: [...t.messages, assistantMsg] }
            : t
        )
      );
    } catch (err) {
      if ((err as Error).name !== 'AbortError') {
        const errMsg: ChatMessage = {
          id: `m-${Date.now()}-err`,
          role: 'assistant',
          content: 'Network error communicating with SKAVIA Admin AI.',
          createdAt: new Date().toISOString(),
          error: true,
        };
        setThreads((prev) =>
          prev.map((t) =>
            t.id === threadId ? { ...t, messages: [...t.messages, errMsg] } : t
          )
        );
      }
    } finally {
      abortRef.current = null;
      setGenerating(false);
    }
  }

  return (
    <div
      className="fixed inset-0 z-50 flex justify-end bg-black/45 backdrop-blur-[2px]"
      role="dialog"
      aria-modal="true"
      aria-label="SKAVIA Admin AI Copilot"
    >
      <div
        className="flex h-full w-full max-w-2xl flex-col border-l shadow-2xl"
        style={{
          backgroundColor: 'var(--bg-surface)',
          borderColor: 'var(--border-subtle)',
          color: 'var(--text-primary)',
        }}
      >
        {/* Header */}
        <div
          className="flex items-center justify-between gap-2 border-b px-4 py-3"
          style={{ borderColor: 'var(--border-subtle)' }}
        >
          <div className="flex items-center gap-2 min-w-0">
            <Sparkles className="h-4 w-4 shrink-0" style={{ color: 'var(--brand-primary)' }} />
            <div className="min-w-0">
              <h2 className="text-sm font-bold truncate">SKAVIA AI Copilot</h2>
              <p className="text-[11px] truncate" style={{ color: 'var(--text-muted)' }}>
                {session.primaryRole} · Scoped Live Tools
              </p>
            </div>
          </div>
          <div className="flex items-center gap-1.5">
            <button
              type="button"
              onClick={handleNewChat}
              className="inline-flex items-center gap-1 rounded-lg border px-2.5 py-1.5 text-xs font-medium hover:bg-[var(--bg-surface-subtle)]"
              style={{ borderColor: 'var(--border-subtle)' }}
            >
              <MessageSquarePlus className="h-3.5 w-3.5" />
              New Chat
            </button>
            <button
              type="button"
              onClick={onClose}
              aria-label="Close AI Copilot"
              className="rounded-lg border p-1.5 hover:bg-[var(--bg-surface-subtle)]"
              style={{ borderColor: 'var(--border-subtle)' }}
            >
              <X className="h-4 w-4" />
            </button>
          </div>
        </div>

        {/* History Bar */}
        <div
          className="border-b px-3 py-2 space-y-2"
          style={{ backgroundColor: 'var(--bg-canvas)', borderColor: 'var(--border-subtle)' }}
        >
          <div className="relative">
            <Search
              className="pointer-events-none absolute left-2.5 top-2 h-3.5 w-3.5"
              style={{ color: 'var(--text-muted)' }}
            />
            <input
              type="text"
              value={searchQuery}
              onChange={(e) => setSearchQuery(e.target.value)}
              placeholder="Search conversations..."
              className="w-full rounded-lg border py-1.5 pl-8 pr-3 text-xs outline-none"
              style={{
                backgroundColor: 'var(--bg-surface)',
                borderColor: 'var(--border-subtle)',
                color: 'var(--text-primary)',
              }}
            />
          </div>
          <div className="flex gap-1.5 overflow-x-auto pb-1">
            {filteredThreads.map((t) => {
              const isActive = t.id === activeThread?.id;
              return (
                <div
                  key={t.id}
                  className={`inline-flex items-center gap-1 rounded-lg border px-2 py-1 text-[11px] shrink-0 ${
                    isActive ? 'font-semibold' : ''
                  }`}
                  style={{
                    backgroundColor: isActive ? 'var(--bg-surface)' : 'var(--bg-surface-subtle)',
                    borderColor: isActive ? 'var(--brand-primary)' : 'var(--border-subtle)',
                  }}
                >
                  {renamingId === t.id ? (
                    <form
                      onSubmit={(e) => {
                        e.preventDefault();
                        const nextTitle = renameText.trim();
                        if (nextTitle) {
                          setThreads((prev) =>
                            prev.map((item) =>
                              item.id === t.id ? { ...item, title: nextTitle } : item
                            )
                          );
                        }
                        setRenamingId(null);
                      }}
                      className="flex items-center gap-1"
                    >
                      <input
                        autoFocus
                        value={renameText}
                        onChange={(e) => setRenameText(e.target.value)}
                        className="w-28 rounded border px-1 py-0.5 text-[11px]"
                        style={{
                          backgroundColor: 'var(--bg-canvas)',
                          borderColor: 'var(--border-subtle)',
                        }}
                      />
                      <button type="submit" aria-label="Save title">
                        <Check className="h-3 w-3" />
                      </button>
                    </form>
                  ) : (
                    <>
                      <button
                        type="button"
                        onClick={() => setActiveId(t.id)}
                        className="max-w-[130px] truncate text-left"
                      >
                        {t.title}
                      </button>
                      <button
                        type="button"
                        aria-label="Rename conversation"
                        onClick={() => {
                          setRenamingId(t.id);
                          setRenameText(t.title);
                        }}
                        className="opacity-60 hover:opacity-100"
                      >
                        <Edit3 className="h-3 w-3" />
                      </button>
                      {confirmDeleteId === t.id ? (
                        <button
                          type="button"
                          onClick={() => {
                            const remaining = threads.filter((item) => item.id !== t.id);
                            if (remaining.length === 0) {
                              const fresh = createEmptyThread();
                              setThreads([fresh]);
                              setActiveId(fresh.id);
                            } else {
                              setThreads(remaining);
                              if (activeId === t.id) setActiveId(remaining[0]!.id);
                            }
                            setConfirmDeleteId(null);
                          }}
                          className="text-red-500 font-semibold"
                        >
                          Confirm?
                        </button>
                      ) : (
                        <button
                          type="button"
                          aria-label="Delete conversation"
                          onClick={() => setConfirmDeleteId(t.id)}
                          className="opacity-60 hover:text-red-500 hover:opacity-100"
                        >
                          <Trash2 className="h-3 w-3" />
                        </button>
                      )}
                    </>
                  )}
                </div>
              );
            })}
          </div>
        </div>

        {/* Messages & Replay Timeline */}
        <div className="flex-1 overflow-y-auto p-4 space-y-4">
          {!activeThread || activeThread.messages.length === 0 ? (
            <div className="rounded-xl border p-5 text-center space-y-3" style={{ borderColor: 'var(--border-subtle)', backgroundColor: 'var(--bg-canvas)' }}>
              <p className="text-sm font-semibold">Ask SKAVIA Admin Copilot</p>
              <p className="text-xs" style={{ color: 'var(--text-secondary)' }}>
                Queries live authorized SKAVIA operational metrics, pending verifications, and open disputes without bypassing RBAC.
              </p>
              <div className="flex flex-wrap justify-center gap-2 pt-1">
                {[
                  'Summarize current dashboard KPIs',
                  'Any pending worker verifications?',
                  'Summarize open disputes',
                ].map((q) => (
                  <button
                    key={q}
                    type="button"
                    onClick={() => void sendPrompt(q)}
                    className="rounded-full border px-3 py-1.5 text-xs hover:bg-[var(--bg-surface-subtle)]"
                    style={{ borderColor: 'var(--border-subtle)' }}
                  >
                    {q}
                  </button>
                ))}
              </div>
            </div>
          ) : (
            activeThread.messages.map((m, idx) => (
              <div
                key={m.id}
                className={`flex flex-col ${m.role === 'user' ? 'items-end' : 'items-start'}`}
              >
                <div
                  className="max-w-[90%] rounded-xl border px-3.5 py-2.5 text-xs leading-relaxed whitespace-pre-wrap"
                  style={{
                    backgroundColor:
                      m.role === 'user'
                        ? 'var(--brand-primary)'
                        : m.error
                          ? 'rgba(220,38,38,0.08)'
                          : 'var(--bg-canvas)',
                    color: m.role === 'user' ? 'var(--on-brand-primary)' : 'var(--text-primary)',
                    borderColor: m.error ? 'rgba(220,38,38,0.35)' : 'var(--border-subtle)',
                  }}
                >
                  {m.content}

                  {/* Tool Execution Timeline (Recorded Replay — Never Re-Executes) */}
                  {m.toolTimeline && m.toolTimeline.length > 0 && (
                    <div
                      className="mt-2.5 pt-2 border-t text-[11px]"
                      style={{ borderColor: 'var(--border-subtle)' }}
                    >
                      <button
                        type="button"
                        onClick={() =>
                          setExpandedTools((prev) => ({ ...prev, [m.id]: !prev[m.id] }))
                        }
                        className="inline-flex items-center gap-1 font-semibold"
                        style={{ color: 'var(--text-secondary)' }}
                      >
                        {expandedTools[m.id] ? (
                          <ChevronDown className="h-3.5 w-3.5" />
                        ) : (
                          <ChevronRight className="h-3.5 w-3.5" />
                        )}
                        <Wrench className="h-3 w-3" />
                        Tool Execution Timeline ({m.toolTimeline.length})
                      </button>
                      {expandedTools[m.id] && (
                        <ul className="mt-1.5 space-y-1">
                          {m.toolTimeline.map((ev, i) => (
                            <li key={`${ev.tool}-${i}`} className="flex items-start justify-between gap-2">
                              <span style={{ color: 'var(--text-secondary)' }}>
                                <code className="font-mono-code">{ev.tool}</code> — {ev.summary}
                              </span>
                              <span
                                className={`shrink-0 rounded px-1.5 py-0.5 text-[10px] font-semibold ${
                                  ev.status === 'completed'
                                    ? 'bg-emerald-500/15 text-emerald-600 dark:text-emerald-300'
                                    : 'bg-red-500/15 text-red-600 dark:text-red-300'
                                }`}
                              >
                                {ev.status}
                              </span>
                            </li>
                          ))}
                        </ul>
                      )}
                    </div>
                  )}

                  {m.role === 'assistant' && (
                    <div className="mt-2 flex items-center gap-2 text-[11px]" style={{ color: 'var(--text-muted)' }}>
                      <button
                        type="button"
                        onClick={() => {
                          void navigator.clipboard?.writeText(m.content);
                          setCopiedId(m.id);
                          setTimeout(() => setCopiedId(null), 1500);
                        }}
                        className="inline-flex items-center gap-1 hover:opacity-100 opacity-80"
                      >
                        {copiedId === m.id ? <Check className="h-3 w-3" /> : <Copy className="h-3 w-3" />}
                        {copiedId === m.id ? 'Copied' : 'Copy'}
                      </button>
                      {idx > 0 && activeThread.messages[idx - 1]?.role === 'user' && !generating && (
                        <button
                          type="button"
                          onClick={() => void sendPrompt(activeThread.messages[idx - 1]!.content)}
                          className={`inline-flex items-center gap-1 ${
                            m.error
                              ? 'text-blue-600 dark:text-blue-400 font-medium'
                              : 'hover:opacity-100 opacity-80'
                          }`}
                        >
                          <RotateCcw className="h-3 w-3" />
                          {m.error ? 'Retry' : 'Regenerate'}
                        </button>
                      )}
                      {m.provider && <span className="ml-auto font-mono-code text-[10px]">{m.provider}</span>}
                    </div>
                  )}
                </div>
              </div>
            ))
          )}
          <div ref={listEndRef} />
        </div>

        {/* Composer */}
        <div className="border-t p-3" style={{ borderColor: 'var(--border-subtle)' }}>
          <div className="flex items-end gap-2">
            <textarea
              rows={2}
              value={input}
              onChange={(e) => setInput(e.target.value)}
              onKeyDown={(e) => {
                if (e.key === 'Enter' && !e.shiftKey) {
                  e.preventDefault();
                  void sendPrompt(input);
                }
              }}
              placeholder="Ask about bookings, pending verifications, or disputes (Enter to send, Shift+Enter newline)..."
              className="flex-1 resize-none rounded-xl border px-3 py-2 text-xs outline-none"
              style={{
                backgroundColor: 'var(--bg-canvas)',
                borderColor: 'var(--border-subtle)',
                color: 'var(--text-primary)',
              }}
            />
            {generating ? (
              <button
                type="button"
                onClick={handleStop}
                aria-label="Stop generation"
                className="rounded-xl border border-red-400/50 bg-red-500/10 px-3 py-2.5 text-xs font-semibold text-red-600 dark:text-red-300"
              >
                <Square className="h-4 w-4" />
              </button>
            ) : (
              <button
                type="button"
                disabled={!input.trim()}
                onClick={() => void sendPrompt(input)}
                aria-label="Send message"
                className="rounded-xl px-3.5 py-2.5 text-xs font-semibold disabled:opacity-40"
                style={{
                  backgroundColor: 'var(--brand-primary)',
                  color: 'var(--on-brand-primary)',
                }}
              >
                <Send className="h-4 w-4" />
              </button>
            )}
          </div>
        </div>
      </div>
    </div>
  );
}