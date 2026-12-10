'use client';

import { useCallback, useEffect, useState } from 'react';
import { Bell, RefreshCw, Send } from 'lucide-react';
import { AdminApiError, apiFetch } from '@/lib/api-client';
import { formatDateTime } from '@/lib/formatters';
import { useAdminSession } from '@/components/shell/SessionProvider';
import { StatusBadge } from '@/components/ui/StatusBadge';
import { EmptyPanel, ErrorPanel, LoadingPanel } from '@/components/ui/StatePanels';

interface AdminNotificationRow {
  id: string;
  user_id: string;
  title: string;
  body: string;
  category: string;
  is_read: boolean;
  created_at: string;
}

export default function NotificationsScreen() {
  const { session, openStepUp } = useAdminSession();
  const [notifications, setNotifications] = useState<AdminNotificationRow[]>([]);
  const [targetMode, setTargetMode] = useState<'all' | 'role' | 'user'>('all');
  const [targetRole, setTargetRole] = useState<'Customer' | 'Worker' | 'Business Client'>('Customer');
  const [targetUserId, setTargetUserId] = useState('');
  const [title, setTitle] = useState('');
  const [body, setBody] = useState('');
  const [category, setCategory] = useState<'system' | 'booking' | 'security' | 'app_update'>('system');
  const [actionRoute, setActionRoute] = useState('');
  const [loading, setLoading] = useState(true);
  const [submitting, setSubmitting] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [statusMessage, setStatusMessage] = useState<string | null>(null);

  const canManage = session.effectivePermissions.includes('system.settings.manage');

  const loadNotifications = useCallback(async () => {
    setLoading(true);
    setError(null);
    try {
      const res = await apiFetch<{ notifications: AdminNotificationRow[] }>(
        '/api/admin/notifications?limit=50'
      );
      setNotifications(res.notifications);
    } catch (err) {
      setError(err instanceof AdminApiError ? err.message : 'Failed loading notifications.');
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    void loadNotifications();
  }, [loadNotifications]);

  async function handleSendBroadcast(e: React.FormEvent) {
    e.preventDefault();
    if (!canManage) return;
    setSubmitting(true);
    setError(null);
    setStatusMessage(null);
    try {
      const res = await apiFetch<{ ok: boolean; sentCount: number }>('/api/admin/notifications', {
        method: 'POST',
        body: JSON.stringify({
          targetMode,
          ...(targetMode === 'role' ? { targetRole } : {}),
          ...(targetMode === 'user' ? { targetUserId: targetUserId.trim() } : {}),
          title: title.trim(),
          body: body.trim(),
          category,
          ...(actionRoute.trim() ? { actionRoute: actionRoute.trim() } : {}),
        }),
      });
      setTitle('');
      setBody('');
      setActionRoute('');
      setStatusMessage(`Dispatched notification to ${res.sentCount} recipient account(s).`);
      await loadNotifications();
    } catch (err) {
      if (err instanceof AdminApiError && err.code === 'STEP_UP_REQUIRED') {
        openStepUp();
        setError('Step-Up verification opened. Complete verification and click Dispatch Broadcast again.');
      } else {
        setError(err instanceof AdminApiError ? err.message : 'Broadcast failed.');
      }
    } finally {
      setSubmitting(false);
    }
  }

  return (
    <div className="space-y-6">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <h1 className="text-2xl font-bold tracking-tight flex items-center gap-2">
            <Bell className="h-6 w-6 text-blue-600" />
            Platform Notifications & Broadcasts
          </h1>
          <p className="text-sm" style={{ color: 'var(--text-muted)' }}>
            Dispatch announcements, security alerts, and release notices with immutable audit logging.
          </p>
        </div>
        <button
          type="button"
          onClick={() => void loadNotifications()}
          className="inline-flex items-center gap-1.5 rounded-lg border px-3 py-1.5 text-xs font-semibold"
          style={{ backgroundColor: 'var(--bg-surface)', borderColor: 'var(--border-subtle)' }}
        >
          <RefreshCw className="h-3.5 w-3.5" />
          Refresh
        </button>
      </div>

      {error && <ErrorPanel message={error} />}
      {statusMessage && (
        <div className="rounded-xl border border-emerald-500/30 bg-emerald-500/10 px-4 py-3 text-xs font-medium text-emerald-700 dark:text-emerald-300">
          {statusMessage}
        </div>
      )}

      <div className="grid grid-cols-1 lg:grid-cols-12 gap-6">
        {canManage && (
          <form
            onSubmit={handleSendBroadcast}
            className="lg:col-span-5 rounded-xl border p-5 space-y-3.5 h-fit"
            style={{ backgroundColor: 'var(--bg-surface)', borderColor: 'var(--border-subtle)' }}
          >
            <h2 className="text-base font-semibold">Compose Broadcast (Step-Up MFA)</h2>

            <div>
              <label className="block text-xs font-semibold uppercase mb-1">Target Audience</label>
              <select
                value={targetMode}
                onChange={(e) => setTargetMode(e.target.value as 'all' | 'role' | 'user')}
                className="w-full rounded-lg border px-3 py-2 text-sm"
                style={{ backgroundColor: 'var(--bg-canvas)', borderColor: 'var(--border-subtle)' }}
              >
                <option value="all">All Registered Platform Accounts</option>
                <option value="role">Specific Account Role</option>
                <option value="user">Single User UUID</option>
              </select>
            </div>

            {targetMode === 'role' && (
              <div>
                <label className="block text-xs font-semibold uppercase mb-1">Role Group</label>
                <select
                  value={targetRole}
                  onChange={(e) =>
                    setTargetRole(e.target.value as 'Customer' | 'Worker' | 'Business Client')
                  }
                  className="w-full rounded-lg border px-3 py-2 text-sm"
                  style={{ backgroundColor: 'var(--bg-canvas)', borderColor: 'var(--border-subtle)' }}
                >
                  <option value="Customer">Individual Customers</option>
                  <option value="Worker">Specialists / Workers</option>
                  <option value="Business Client">Business & Organization Clients</option>
                </select>
              </div>
            )}

            {targetMode === 'user' && (
              <div>
                <label className="block text-xs font-semibold uppercase mb-1">Recipient User UUID</label>
                <input
                  type="text"
                  required
                  value={targetUserId}
                  onChange={(e) => setTargetUserId(e.target.value)}
                  placeholder="User UUID..."
                  className="w-full rounded-lg border px-3 py-2 text-sm font-mono-code"
                  style={{ backgroundColor: 'var(--bg-canvas)', borderColor: 'var(--border-subtle)' }}
                />
              </div>
            )}

            <div>
              <label className="block text-xs font-semibold uppercase mb-1">Category</label>
              <select
                value={category}
                onChange={(e) =>
                  setCategory(e.target.value as 'system' | 'booking' | 'security' | 'app_update')
                }
                className="w-full rounded-lg border px-3 py-2 text-sm"
                style={{ backgroundColor: 'var(--bg-canvas)', borderColor: 'var(--border-subtle)' }}
              >
                <option value="system">System Announcement</option>
                <option value="booking">Booking / Operations</option>
                <option value="security">Security Advisory</option>
                <option value="app_update">App Release Update</option>
              </select>
            </div>

            <div>
              <label className="block text-xs font-semibold uppercase mb-1">Notification Title</label>
              <input
                type="text"
                required
                minLength={3}
                maxLength={150}
                value={title}
                onChange={(e) => setTitle(e.target.value)}
                placeholder="e.g. Scheduled Maintenance Notice"
                className="w-full rounded-lg border px-3 py-2 text-sm"
                style={{ backgroundColor: 'var(--bg-canvas)', borderColor: 'var(--border-subtle)' }}
              />
            </div>

            <div>
              <label className="block text-xs font-semibold uppercase mb-1">Message Body</label>
              <textarea
                rows={3}
                required
                minLength={5}
                maxLength={1000}
                value={body}
                onChange={(e) => setBody(e.target.value)}
                placeholder="Write concise operational details..."
                className="w-full rounded-lg border px-3 py-2 text-sm"
                style={{ backgroundColor: 'var(--bg-canvas)', borderColor: 'var(--border-subtle)' }}
              />
            </div>

            <div>
              <label className="block text-xs font-semibold uppercase mb-1">
                Deep-Link Route (Optional)
              </label>
              <input
                type="text"
                maxLength={120}
                value={actionRoute}
                onChange={(e) => setActionRoute(e.target.value)}
                placeholder="e.g. /notifications"
                className="w-full rounded-lg border px-3 py-2 text-sm font-mono-code"
                style={{ backgroundColor: 'var(--bg-canvas)', borderColor: 'var(--border-subtle)' }}
              />
            </div>

            <button
              type="submit"
              disabled={submitting}
              className="w-full inline-flex items-center justify-center gap-1.5 rounded-lg px-4 py-2.5 text-xs font-semibold text-white disabled:opacity-50"
              style={{ backgroundColor: 'var(--brand-primary)', color: 'var(--on-brand-primary)' }}
            >
              <Send className="h-3.5 w-3.5" />
              {submitting ? 'Dispatching...' : 'Dispatch Broadcast'}
            </button>
          </form>
        )}

        <div className={canManage ? 'lg:col-span-7 space-y-3' : 'lg:col-span-12 space-y-3'}>
          <h2 className="text-base font-semibold">Recent Notification Delivery Log</h2>
          {loading ? (
            <LoadingPanel />
          ) : notifications.length === 0 ? (
            <EmptyPanel
              title="No platform notifications yet"
              description="System broadcasts and transactional notifications appear here once sent."
            />
          ) : (
            <div className="space-y-2.5">
              {notifications.map((n) => (
                <div
                  key={n.id}
                  className="rounded-xl border p-4 space-y-1.5"
                  style={{ backgroundColor: 'var(--bg-surface)', borderColor: 'var(--border-subtle)' }}
                >
                  <div className="flex items-start justify-between gap-2">
                    <div>
                      <p className="text-sm font-semibold">{n.title}</p>
                      <p className="text-xs font-mono-code" style={{ color: 'var(--text-muted)' }}>
                        User: {n.user_id.slice(0, 8)} &middot; {formatDateTime(n.created_at)}
                      </p>
                    </div>
                    <div className="flex items-center gap-1.5">
                      <StatusBadge status={n.category} variant="info" />
                      <StatusBadge status={n.is_read ? 'Read' : 'Unread'} />
                    </div>
                  </div>
                  <p className="text-xs" style={{ color: 'var(--text-muted)' }}>
                    {n.body}
                  </p>
                </div>
              ))}
            </div>
          )}
        </div>
      </div>
    </div>
  );
}
