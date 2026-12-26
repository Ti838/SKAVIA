'use client';

import { formatDateTime } from '@/lib/formatters';
import type { AdminSessionDto, AuditLogDto } from '@/lib/types';
import { DataTable, type TableColumn } from '@/components/ui/DataTable';
import { SideDrawer } from '@/components/ui/SideDrawer';
import { StatusBadge } from '@/components/ui/StatusBadge';
import { ErrorPanel, LoadingPanel } from '@/components/ui/StatePanels';
import { useSecurity } from './use-security';

export default function SecurityScreen() {
  const {
    session,
    tab,
    setTab,
    logs,
    loginEvents,
    passkeys,
    incidents,
    sessions,
    settings,
    settingDrafts,
    setSettingDrafts,
    savingSettingKey,
    backups,
    selectedLog,
    setSelectedLog,
    incTitle,
    setIncTitle,
    incSeverity,
    setIncSeverity,
    incSummary,
    setIncSummary,
    updatingIncidentId,
    loading,
    error,
    loadSecurityData,
    handleCreateIncident,
    handleUpdateIncidentStatus,
    handleRevokeSession,
    handleSaveSystemSetting,
  } = useSecurity();

  const auditCols: TableColumn<AuditLogDto>[] = [
    {
      key: 'action',
      header: 'Action',
      render: (r) => <span className="font-mono-code text-xs font-semibold">{r.action}</span>,
    },
    {
      key: 'entity',
      header: 'Target Entity',
      render: (r) => `${r.entity_type} ${r.entity_id ? `(${r.entity_id.slice(0, 12)})` : ''}`,
    },
    { key: 'actor', header: 'Actor', render: (r) => r.user_id || 'System' },
    { key: 'ip', header: 'IP', render: (r) => r.ip_address || '—' },
    { key: 'time', header: 'Timestamp', render: (r) => formatDateTime(r.created_at) },
  ];

  const sessionCols: TableColumn<AdminSessionDto>[] = [
    { key: 'user', header: 'Admin UID', render: (r) => <span className="font-mono-code text-xs">{r.user_id}</span> },
    { key: 'device', header: 'Device', render: (r) => r.device_label || 'Web' },
    { key: 'ip', header: 'IP', render: (r) => r.ip_address || '—' },
    {
      key: 'status',
      header: 'State',
      render: (r) => <StatusBadge status={r.revoked_at ? 'Revoked' : 'Active'} />,
    },
    {
      key: 'action',
      header: 'Control',
      sortable: false,
      align: 'right',
      render: (r) =>
        !r.revoked_at ? (
          <button
            type="button"
            onClick={() => void handleRevokeSession(r.session_id)}
            className="rounded-lg bg-red-600 px-3 py-1 text-xs font-semibold text-white"
          >
            Force Revoke
          </button>
        ) : (
          <span className="text-xs" style={{ color: 'var(--text-muted)' }}>
            Revoked {formatDateTime(r.revoked_at)}
          </span>
        ),
    },
  ];

  return (
    <div className="space-y-5">
      <div>
        <h1 className="font-heading text-3xl font-extrabold tracking-tight">Security</h1>
        <p className="text-sm mt-1" style={{ color: 'var(--text-secondary)' }}>
          Activity log, incidents, signed-in sessions and backups.
        </p>
      </div>

      <div className="flex flex-wrap gap-2">
        {(
          [
            ['audit', 'Activity log'],
            ['telemetry', `Sign-ins and passkeys (${loginEvents.length})`],
            ['incidents', 'Security Incidents'],
            ['sessions', 'Active Admin Sessions'],
            ['backups', 'Backups & System Settings'],
          ] as const
        ).map(([key, label]) => (
          <button
            key={key}
            type="button"
            onClick={() => setTab(key)}
            className={`rounded-lg px-3.5 py-2 text-xs font-semibold border ${
              tab === key ? 'bg-blue-700 text-white border-blue-700' : ''
            }`}
            style={tab !== key ? { borderColor: 'var(--border-subtle)' } : undefined}
          >
            {label}
          </button>
        ))}
      </div>

      {error && <ErrorPanel message={error} onRetry={() => void loadSecurityData()} />}

      {loading ? (
        <LoadingPanel />
      ) : tab === 'audit' ? (
        <DataTable
          columns={auditCols}
          rows={logs}
          exportName="skavia-audit-log"
          searchLabel="Search the audit log"
          rowKey={(r) => r.audit_id}
          onRowClick={(r) => setSelectedLog(r)}
        />
      ) : tab === 'telemetry' ? (
        <div className="grid grid-cols-1 lg:grid-cols-12 gap-6">
          <div
            className="lg:col-span-8 rounded-2xl border p-5 space-y-3"
            style={{ backgroundColor: 'var(--bg-surface)', borderColor: 'var(--border-subtle)' }}
          >
            <h2 className="text-base font-semibold">Authentication &amp; Surface Attempt Telemetry</h2>
            {loginEvents.length === 0 ? (
              <p className="text-xs" style={{ color: 'var(--text-muted)' }}>
                No authentication telemetry logged yet.
              </p>
            ) : (
              <div className="space-y-2 max-h-[480px] overflow-y-auto">
                {loginEvents.map((ev) => (
                  <div
                    key={ev.event_id}
                    className="rounded-lg border p-3 text-xs flex flex-wrap items-center justify-between gap-2"
                    style={{ borderColor: 'var(--border-subtle)' }}
                  >
                    <div>
                      <p className="font-semibold">
                        {ev.email || ev.user_id || 'Unknown Actor'}{' '}
                        {ev.surface ? `(${ev.surface})` : ''}
                      </p>
                      <p style={{ color: 'var(--text-muted)' }}>
                        IP: {ev.ip_address || '—'} &middot; Method: {ev.mfa_method || 'password'} &middot; {formatDateTime(ev.created_at)}
                      </p>
                      {ev.failure_reason && (
                        <p className="text-red-600 mt-0.5">{ev.failure_reason}</p>
                      )}
                    </div>
                    <StatusBadge status={ev.outcome} />
                  </div>
                ))}
              </div>
            )}
          </div>

          <div
            className="lg:col-span-4 rounded-2xl border p-5 space-y-3"
            style={{ backgroundColor: 'var(--bg-surface)', borderColor: 'var(--border-subtle)' }}
          >
            <h2 className="text-base font-semibold">Enrolled Admin Passkeys ({passkeys.length})</h2>
            {passkeys.length === 0 ? (
              <p className="text-xs" style={{ color: 'var(--text-muted)' }}>
                No WebAuthn passkeys registered yet.
              </p>
            ) : (
              passkeys.map((pk) => (
                <div key={pk.credential_id} className="rounded-lg border p-3 text-xs space-y-1" style={{ borderColor: 'var(--border-subtle)' }}>
                  <div className="flex items-center justify-between">
                    <span className="font-semibold">{pk.friendly_name}</span>
                    <StatusBadge status={pk.revoked_at ? 'Revoked' : 'Active'} />
                  </div>
                  <p className="font-mono-code text-[11px]" style={{ color: 'var(--text-muted)' }}>
                    UID: {pk.user_id}
                  </p>
                </div>
              ))
            )}
          </div>
        </div>
      ) : tab === 'sessions' ? (
        <DataTable
          columns={sessionCols}
          rows={sessions}
          rowKey={(r) => r.session_id}
        />
      ) : tab === 'incidents' ? (
        <div className="grid grid-cols-1 lg:grid-cols-12 gap-6">
          <form
            onSubmit={handleCreateIncident}
            className="lg:col-span-4 rounded-2xl border p-5 space-y-3 h-fit"
            style={{ backgroundColor: 'var(--bg-surface)', borderColor: 'var(--border-subtle)' }}
          >
            <h2 className="text-base font-semibold">Log Security Incident</h2>
            <input
              type="text"
              required
              minLength={5}
              value={incTitle}
              onChange={(e) => setIncTitle(e.target.value)}
              placeholder="Incident Title"
              className="w-full rounded-lg border px-3 py-2 text-sm"
              style={{ backgroundColor: 'var(--bg-canvas)', borderColor: 'var(--border-subtle)' }}
            />
            <select
              value={incSeverity}
              onChange={(e) =>
                setIncSeverity(e.target.value as 'Low' | 'Medium' | 'High' | 'Critical')
              }
              className="w-full rounded-lg border px-3 py-2 text-sm"
              style={{ backgroundColor: 'var(--bg-canvas)', borderColor: 'var(--border-subtle)' }}
            >
              <option value="Low">Low</option>
              <option value="Medium">Medium</option>
              <option value="High">High</option>
              <option value="Critical">Critical</option>
            </select>
            <textarea
              rows={3}
              required
              minLength={10}
              value={incSummary}
              onChange={(e) => setIncSummary(e.target.value)}
              placeholder="Containment observations and affected scope..."
              className="w-full rounded-lg border p-2.5 text-sm"
              style={{ backgroundColor: 'var(--bg-canvas)', borderColor: 'var(--border-subtle)' }}
            />
            <button
              type="submit"
              className="w-full rounded-lg px-4 py-2 text-xs font-semibold text-white"
              style={{ backgroundColor: '#DC2626' }}
            >
              Open Incident Ticket
            </button>
          </form>

          <div className="lg:col-span-8 space-y-3">
            {incidents.length === 0 ? (
              <div
                className="rounded-2xl border p-6 text-xs"
                style={{
                  backgroundColor: 'var(--bg-surface)',
                  borderColor: 'var(--border-subtle)',
                  color: 'var(--text-muted)',
                }}
              >
                No security incidents logged. Use the form on the left to open an audited ticket.
              </div>
            ) : (
              incidents.map((inc) => (
                <div
                  key={inc.incident_id}
                  className="rounded-2xl border p-4 space-y-2.5"
                  style={{ backgroundColor: 'var(--bg-surface)', borderColor: 'var(--border-subtle)' }}
                >
                  <div className="flex flex-wrap items-center justify-between gap-2">
                    <p className="font-semibold text-sm">{inc.title}</p>
                    <div className="flex gap-1.5">
                      <StatusBadge status={inc.severity} />
                      <StatusBadge status={inc.status} />
                    </div>
                  </div>
                  <p className="text-xs leading-relaxed" style={{ color: 'var(--text-secondary)' }}>
                    {inc.summary}
                  </p>
                  {inc.status !== 'Closed' && (
                    <div
                      className="pt-2 border-t flex flex-wrap items-center justify-between gap-2 text-xs"
                      style={{ borderColor: 'var(--border-subtle)' }}
                    >
                      <span style={{ color: 'var(--text-muted)' }}>
                        Transition state (Step-Up MFA):
                      </span>
                      <div className="flex flex-wrap gap-1.5">
                        {(['Investigating', 'Contained', 'Resolved', 'Closed'] as const)
                          .filter((s) => s !== inc.status)
                          .map((nextStatus) => (
                            <button
                              key={nextStatus}
                              type="button"
                              disabled={updatingIncidentId === inc.incident_id}
                              onClick={() => void handleUpdateIncidentStatus(inc.incident_id, nextStatus)}
                              className="rounded-md border px-2.5 py-1 text-[11px] font-semibold hover:bg-slate-100 dark:hover:bg-slate-800 disabled:opacity-50"
                              style={{ borderColor: 'var(--border-subtle)' }}
                            >
                              {nextStatus}
                            </button>
                          ))}
                      </div>
                    </div>
                  )}
                </div>
              ))
            )}
          </div>
        </div>
      ) : (
        <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
          <div
            className="rounded-2xl border p-5 space-y-3"
            style={{ backgroundColor: 'var(--bg-surface)', borderColor: 'var(--border-subtle)' }}
          >
            <h2 className="text-base font-semibold">Restore & Backup Verification Log</h2>
            {backups.length === 0 ? (
              <p className="text-xs" style={{ color: 'var(--text-muted)' }}>
                No backup restore drills recorded yet.
              </p>
            ) : (
              backups.map((b) => (
                <div key={b.verification_id} className="flex items-center justify-between text-xs py-2 border-b" style={{ borderColor: 'var(--border-subtle)' }}>
                  <div>
                    <p className="font-semibold">{b.environment} · {b.restore_target}</p>
                    <p style={{ color: 'var(--text-muted)' }}>{formatDateTime(b.verified_at)}</p>
                  </div>
                  <StatusBadge status={b.status} />
                </div>
              ))
            )}
          </div>

          <div
            className="rounded-2xl border p-5 space-y-3"
            style={{ backgroundColor: 'var(--bg-surface)', borderColor: 'var(--border-subtle)' }}
          >
            <h2 className="text-base font-semibold">Governance System Settings</h2>
            {settings.map((s) => (
              <div key={s.setting_key} className="text-xs py-2 border-b space-y-1.5" style={{ borderColor: 'var(--border-subtle)' }}>
                <div className="flex items-center justify-between gap-2">
                  <p className="font-mono-code font-semibold">{s.setting_key}</p>
                  {session.effectivePermissions.includes('system.settings.manage') && (
                    <button
                      type="button"
                      disabled={savingSettingKey === s.setting_key}
                      onClick={() => void handleSaveSystemSetting(s.setting_key)}
                      className="rounded px-2.5 py-1 text-[11px] font-semibold text-white"
                      style={{ backgroundColor: 'var(--brand-primary)', color: 'var(--on-brand-primary)' }}
                    >
                      {savingSettingKey === s.setting_key ? 'Saving...' : 'Save Setting (Step-Up)'}
                    </button>
                  )}
                </div>
                <p style={{ color: 'var(--text-muted)' }}>{s.description || 'System parameter'}</p>
                {session.effectivePermissions.includes('system.settings.manage') ? (
                  <textarea
                    rows={3}
                    value={settingDrafts[s.setting_key] ?? JSON.stringify(s.setting_value, null, 2)}
                    onChange={(e) =>
                      setSettingDrafts((prev) => ({ ...prev, [s.setting_key]: e.target.value }))
                    }
                    className="w-full rounded bg-slate-900 text-slate-100 p-2 font-mono-code text-xs"
                  />
                ) : (
                  <pre className="rounded bg-slate-900 text-slate-100 p-2 overflow-x-auto">
                    {JSON.stringify(s.setting_value, null, 2)}
                  </pre>
                )}
              </div>
            ))}
          </div>
        </div>
      )}

      <SideDrawer
        open={Boolean(selectedLog)}
        title={selectedLog?.action || 'Audit Entry'}
        subtitle={selectedLog ? formatDateTime(selectedLog.created_at) : undefined}
        onClose={() => setSelectedLog(null)}
      >
        {selectedLog && (
          <pre className="rounded-xl bg-slate-950 text-slate-100 p-4 text-xs font-mono-code overflow-x-auto">
            {JSON.stringify(selectedLog, null, 2)}
          </pre>
        )}
      </SideDrawer>
    </div>
  );
}
