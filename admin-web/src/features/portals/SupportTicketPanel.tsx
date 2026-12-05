'use client';

import { useCallback, useEffect, useState } from 'react';
import { Headphones, MessageSquarePlus, RefreshCw, RotateCcw, Send } from 'lucide-react';
import { getCurrentFirebaseIdToken } from '@/lib/firebase-client';
import { EmptyPanel } from '@/components/ui/StatePanels';

interface PublicTicketMessage {
  message_id: string;
  sender_role: string;
  body: string;
  created_at: string;
}

interface PublicSupportTicket {
  ticket_id: string;
  ticket_number: string;
  category: string;
  priority: string;
  subject: string;
  status: string;
  created_at: string;
  ticket_messages?: PublicTicketMessage[];
}

const CUSTOMER_CATEGORIES = [
  'Booking Issue',
  'Payment & Receipt',
  'Refund Inquiry',
  'Specialist Conduct',
  'Safety Escalation',
  'Technical Problem',
];

const WORKER_CATEGORIES = [
  'Account Problem',
  'Verification Problem',
  'Project Assignment Issue',
  'Payment & Payout Question',
  'Customer Dispute',
  'Technical Problem',
];

export function SupportTicketPanel({
  requesterRole,
}: {
  requesterRole: 'customer' | 'worker' | 'business' | 'team_leader';
}) {
  const categories = requesterRole === 'worker' || requesterRole === 'team_leader'
    ? WORKER_CATEGORIES
    : CUSTOMER_CATEGORIES;

  const [tickets, setTickets] = useState<PublicSupportTicket[]>([]);
  const [category, setCategory] = useState<string>(categories[0] ?? 'General');
  const [priority, setPriority] = useState<'Low' | 'Medium' | 'High' | 'Urgent'>('Medium');
  const [subject, setSubject] = useState('');
  const [description, setDescription] = useState('');
  const [replyDraft, setReplyDraft] = useState<Record<string, string>>({});
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [notice, setNotice] = useState<string | null>(null);

  const loadTickets = useCallback(async () => {
    const token = await getCurrentFirebaseIdToken();
    if (!token) return;
    try {
      const res = await fetch('/api/public/support/tickets', {
        headers: { Authorization: `Bearer ${token}` },
      });
      if (!res.ok) return;
      const body = (await res.json()) as { tickets?: PublicSupportTicket[] };
      setTickets(body.tickets ?? []);
    } catch {
      // Handled silently when unauthenticated
    }
  }, []);

  useEffect(() => {
    void loadTickets();
  }, [loadTickets]);

  async function handleCreateTicket(e: React.FormEvent) {
    e.preventDefault();
    setBusy(true);
    setError(null);
    setNotice(null);
    try {
      const token = await getCurrentFirebaseIdToken();
      if (!token) throw new Error('Sign in required before opening a support ticket.');
      const res = await fetch('/api/public/support/tickets', {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          Authorization: `Bearer ${token}`,
        },
        body: JSON.stringify({
          requesterRole,
          category,
          priority,
          subject,
          description,
        }),
      });
      const body = (await res.json().catch(() => ({}))) as {
        ticket?: { ticket_number?: string };
        error?: string;
      };
      if (!res.ok) throw new Error(body.error || 'Failed to submit support ticket.');
      setSubject('');
      setDescription('');
      setNotice(`Support ticket ${body.ticket?.ticket_number ?? ''} submitted cleanly.`);
      await loadTickets();
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Unable to create ticket.');
    } finally {
      setBusy(false);
    }
  }

  async function handleReplyOrReopen(ticketId: string, action: 'reply' | 'reopen') {
    const bodyText = (replyDraft[ticketId] || '').trim();
    if (!bodyText) return;
    setBusy(true);
    setError(null);
    try {
      const token = await getCurrentFirebaseIdToken();
      if (!token) throw new Error('Sign in required.');
      const res = await fetch(`/api/public/support/tickets/${ticketId}`, {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          Authorization: `Bearer ${token}`,
        },
        body: JSON.stringify({ action, body: bodyText }),
      });
      const data = (await res.json().catch(() => ({}))) as { error?: string };
      if (!res.ok) throw new Error(data.error || 'Unable to update ticket.');
      setReplyDraft((prev) => ({ ...prev, [ticketId]: '' }));
      await loadTickets();
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Ticket update failed.');
    } finally {
      setBusy(false);
    }
  }

  return (
    <div
      className="rounded-2xl border p-5 sm:p-6 space-y-5"
      style={{ backgroundColor: 'var(--bg-surface)', borderColor: 'var(--border-subtle)' }}
    >
      <div className="flex flex-wrap items-center justify-between gap-2">
        <div className="flex items-center gap-2">
          <Headphones className="h-5 w-5 text-blue-600 dark:text-blue-400" />
          <div>
            <h2 className="text-base sm:text-lg font-bold" style={{ color: 'var(--text-primary)' }}>
              SKAVIA Helpline &amp; Support Tickets
            </h2>
            <p className="text-xs" style={{ color: 'var(--text-secondary)' }}>
              Create tracked tickets, reply to support agents, or reopen resolved cases.
            </p>
          </div>
        </div>
        <button
          type="button"
          onClick={() => void loadTickets()}
          className="inline-flex items-center gap-1 px-2.5 py-1 rounded-lg border text-xs font-semibold"
          style={{ borderColor: 'var(--border-subtle)', color: 'var(--text-primary)' }}
        >
          <RefreshCw className="h-3.5 w-3.5" />
          Refresh Tickets
        </button>
      </div>

      {error && (
        <div className="rounded-xl border border-red-500/30 bg-red-500/10 px-3.5 py-2.5 text-xs text-red-600 dark:text-red-300">
          {error}
        </div>
      )}
      {notice && (
        <div className="rounded-xl border border-emerald-500/30 bg-emerald-500/10 px-3.5 py-2.5 text-xs text-emerald-700 dark:text-emerald-300">
          {notice}
        </div>
      )}

      <form onSubmit={handleCreateTicket} className="grid grid-cols-1 md:grid-cols-2 gap-3 text-xs">
        <select
          value={category}
          onChange={(e) => setCategory(e.target.value)}
          className="rounded-xl border px-3 py-2 bg-transparent"
          style={{ borderColor: 'var(--border-subtle)', color: 'var(--text-primary)' }}
        >
          {categories.map((cat) => (
            <option key={cat} value={cat}>
              {cat}
            </option>
          ))}
        </select>
        <select
          value={priority}
          onChange={(e) => setPriority(e.target.value as 'Low' | 'Medium' | 'High' | 'Urgent')}
          className="rounded-xl border px-3 py-2 bg-transparent"
          style={{ borderColor: 'var(--border-subtle)', color: 'var(--text-primary)' }}
        >
          <option value="Low">Priority: Low</option>
          <option value="Medium">Priority: Medium</option>
          <option value="High">Priority: High</option>
          <option value="Urgent">Priority: Urgent</option>
        </select>
        <input
          required
          minLength={4}
          value={subject}
          onChange={(e) => setSubject(e.target.value)}
          placeholder="Concise issue summary..."
          className="md:col-span-2 rounded-xl border px-3 py-2 bg-transparent"
          style={{ borderColor: 'var(--border-subtle)', color: 'var(--text-primary)' }}
        />
        <textarea
          required
          minLength={10}
          rows={3}
          value={description}
          onChange={(e) => setDescription(e.target.value)}
          placeholder="Describe your issue, booking/payout reference, or discrepancy..."
          className="md:col-span-2 rounded-xl border px-3 py-2 bg-transparent"
          style={{ borderColor: 'var(--border-subtle)', color: 'var(--text-primary)' }}
        />
        <div className="md:col-span-2">
          <button
            type="submit"
            disabled={busy}
            className="inline-flex items-center gap-1.5 rounded-xl bg-blue-600 hover:bg-blue-500 text-white px-4 py-2 text-xs font-semibold disabled:opacity-50"
          >
            <MessageSquarePlus className="h-3.5 w-3.5" />
            {busy ? 'Submitting...' : 'Open Support Ticket'}
          </button>
        </div>
      </form>

      {tickets.length === 0 ? (
        <EmptyPanel
          title="No Support Tickets Yet"
          description="Submitted tickets and responses from SKAVIA Support will appear here."
        />
      ) : (
        <div className="space-y-3">
          {tickets.map((t) => (
            <div
              key={t.ticket_id}
              className="rounded-xl border p-4 space-y-2 text-xs"
              style={{ backgroundColor: 'var(--bg-canvas)', borderColor: 'var(--border-subtle)' }}
            >
              <div className="flex flex-wrap items-center justify-between gap-2">
                <div>
                  <span className="font-mono-code font-bold px-2 py-0.5 rounded bg-blue-500/10 text-blue-600 dark:text-blue-400 mr-2">
                    {t.ticket_number}
                  </span>
                  <strong style={{ color: 'var(--text-primary)' }}>{t.subject}</strong>
                </div>
                <span className="font-mono-code text-[11px] px-2 py-0.5 rounded bg-slate-500/15">
                  {t.status} · {t.priority}
                </span>
              </div>
              <p style={{ color: 'var(--text-muted)' }}>
                {t.category} · Opened {t.created_at.slice(0, 10)}
              </p>

              {(t.ticket_messages ?? []).map((m) => (
                <div
                  key={m.message_id}
                  className="rounded-lg border px-3 py-2"
                  style={{ borderColor: 'var(--border-subtle)', backgroundColor: 'var(--bg-surface)' }}
                >
                  <span className="font-semibold uppercase text-[10px]">{m.sender_role}</span>
                  <p className="mt-0.5">{m.body}</p>
                </div>
              ))}

              <div className="flex flex-wrap items-center gap-2 pt-1">
                <input
                  value={replyDraft[t.ticket_id] ?? ''}
                  onChange={(e) =>
                    setReplyDraft((prev) => ({ ...prev, [t.ticket_id]: e.target.value }))
                  }
                  placeholder={
                    t.status === 'RESOLVED' || t.status === 'CLOSED'
                      ? 'Reason to reopen this ticket...'
                      : 'Add a follow-up message...'
                  }
                  className="flex-1 min-w-[200px] rounded-lg border px-3 py-1.5 bg-transparent"
                  style={{ borderColor: 'var(--border-subtle)', color: 'var(--text-primary)' }}
                />
                {t.status === 'RESOLVED' || t.status === 'CLOSED' ? (
                  <button
                    type="button"
                    disabled={busy || !(replyDraft[t.ticket_id] ?? '').trim()}
                    onClick={() => void handleReplyOrReopen(t.ticket_id, 'reopen')}
                    className="inline-flex items-center gap-1 rounded-lg border px-3 py-1.5 font-semibold"
                    style={{ borderColor: 'var(--border-subtle)', color: 'var(--text-primary)' }}
                  >
                    <RotateCcw className="h-3.5 w-3.5" />
                    Reopen
                  </button>
                ) : (
                  <button
                    type="button"
                    disabled={busy || !(replyDraft[t.ticket_id] ?? '').trim()}
                    onClick={() => void handleReplyOrReopen(t.ticket_id, 'reply')}
                    className="inline-flex items-center gap-1 rounded-lg bg-blue-600 text-white px-3 py-1.5 font-semibold disabled:opacity-50"
                  >
                    <Send className="h-3.5 w-3.5" />
                    Reply
                  </button>
                )}
              </div>
            </div>
          ))}
        </div>
      )}
    </div>
  );
}
