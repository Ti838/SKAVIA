'use client';

import { useCallback, useEffect, useState } from 'react';
import { AdminApiError, apiFetch } from '@/lib/api-client';
import type {
  AdminLoginEventDto,
  AdminPasskeyDto,
  AdminSessionDto,
  AuditLogDto,
  SecurityIncidentDto,
} from '@/lib/types';
import { useAdminSession } from '@/components/shell/SessionProvider';

interface SystemSettingRow {
  setting_key: string;
  setting_value: unknown;
  description: string | null;
  updated_at: string;
}

interface BackupLogRow {
  verification_id: string;
  environment: string;
  restore_target: string;
  status: string;
  verified_at: string;
  rpo_minutes: number | null;
  rto_minutes: number | null;
}

/** What SecurityScreen knows and does; the screen itself only lays it out. */
export function useSecurity() {
  const { session, openStepUp } = useAdminSession();

  const [tab, setTab] = useState<'audit' | 'telemetry' | 'incidents' | 'sessions' | 'backups'>('audit');

  const [logs, setLogs] = useState<AuditLogDto[]>([]);

  const [loginEvents, setLoginEvents] = useState<AdminLoginEventDto[]>([]);

  const [passkeys, setPasskeys] = useState<AdminPasskeyDto[]>([]);

  const [incidents, setIncidents] = useState<SecurityIncidentDto[]>([]);

  const [sessions, setSessions] = useState<AdminSessionDto[]>([]);

  const [settings, setSettings] = useState<SystemSettingRow[]>([]);

  const [settingDrafts, setSettingDrafts] = useState<Record<string, string>>({});

  const [savingSettingKey, setSavingSettingKey] = useState<string | null>(null);

  const [backups, setBackups] = useState<BackupLogRow[]>([]);

  const [selectedLog, setSelectedLog] = useState<AuditLogDto | null>(null);

  const [incTitle, setIncTitle] = useState('');

  const [incSeverity, setIncSeverity] = useState<'Low' | 'Medium' | 'High' | 'Critical'>('High');

  const [incSummary, setIncSummary] = useState('');

  const [updatingIncidentId, setUpdatingIncidentId] = useState<string | null>(null);

  const [loading, setLoading] = useState(true);

  const [error, setError] = useState<string | null>(null);

  const loadSecurityData = useCallback(async () => {
    setLoading(true);
    setError(null);
    try {
      const [lRes, iRes, sRes, cfgRes, ovRes] = await Promise.all([
        apiFetch<{ logs: AuditLogDto[] }>('/api/admin/security/audit-logs?limit=150'),
        apiFetch<{ incidents: SecurityIncidentDto[] }>('/api/admin/security/incidents'),
        apiFetch<{ sessions: AdminSessionDto[] }>('/api/admin/security/sessions'),
        apiFetch<{ settings: SystemSettingRow[]; backups: BackupLogRow[] }>(
          '/api/admin/security/settings'
        ),
        apiFetch<{ loginEvents: AdminLoginEventDto[]; passkeys: AdminPasskeyDto[] }>(
          '/api/admin/security/overview'
        ).catch(() => ({ loginEvents: [], passkeys: [] })),
      ]);
      setLogs(lRes.logs);
      setIncidents(iRes.incidents);
      setSessions(sRes.sessions);
      setSettings(cfgRes.settings);
      const nextDrafts: Record<string, string> = {};
      for (const s of cfgRes.settings) {
        nextDrafts[s.setting_key] = JSON.stringify(s.setting_value, null, 2);
      }
      setSettingDrafts(nextDrafts);
      setBackups(cfgRes.backups);
      setLoginEvents(ovRes.loginEvents);
      setPasskeys(ovRes.passkeys);
    } catch (err) {
      setError(err instanceof AdminApiError ? err.message : 'Failed loading security center.');
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    void loadSecurityData();
  }, [loadSecurityData]);

  async function handleCreateIncident(e: React.FormEvent) {
    e.preventDefault();
    setError(null);
    try {
      await apiFetch('/api/admin/security/incidents', {
        method: 'POST',
        body: JSON.stringify({
          title: incTitle.trim(),
          severity: incSeverity,
          summary: incSummary.trim(),
        }),
      });
      setIncTitle('');
      setIncSummary('');
      await loadSecurityData();
    } catch (err) {
      setError(err instanceof AdminApiError ? err.message : 'Failed logging incident.');
    }
  }

  async function handleUpdateIncidentStatus(
    incidentId: string,
    status: 'Investigating' | 'Contained' | 'Resolved' | 'Closed'
  ) {
    setError(null);
    setUpdatingIncidentId(incidentId);
    try {
      await apiFetch('/api/admin/security/incidents', {
        method: 'PATCH',
        body: JSON.stringify({
          incidentId,
          status,
          containmentNote: `Transitioned to ${status} via Security Center`,
        }),
      });
      await loadSecurityData();
    } catch (err) {
      setError(err instanceof AdminApiError ? err.message : 'Failed updating incident status.');
    } finally {
      setUpdatingIncidentId(null);
    }
  }

  async function handleRevokeSession(sessionId: string) {
    setError(null);
    try {
      await apiFetch('/api/admin/security/sessions', {
        method: 'DELETE',
        body: JSON.stringify({ sessionId }),
      });
      await loadSecurityData();
    } catch (err) {
      setError(err instanceof AdminApiError ? err.message : 'Failed revoking session.');
    }
  }

  async function handleSaveSystemSetting(settingKey: string) {
    setError(null);
    setSavingSettingKey(settingKey);
    try {
      const parsedValue = JSON.parse(settingDrafts[settingKey] ?? '{}');
      const res = await apiFetch<{ settings: SystemSettingRow[] }>('/api/admin/security/settings', {
        method: 'POST',
        body: JSON.stringify({ settingKey, settingValue: parsedValue }),
      });
      setSettings(res.settings);
    } catch (err) {
      if (err instanceof AdminApiError && err.code === 'STEP_UP_REQUIRED') {
        openStepUp();
      }
      setError(
        err instanceof AdminApiError
          ? err.message
          : err instanceof SyntaxError
            ? `Invalid JSON syntax for ${settingKey}.`
            : 'Failed updating system setting.'
      );
    } finally {
      setSavingSettingKey(null);
    }
  }

  return {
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
  };
}
