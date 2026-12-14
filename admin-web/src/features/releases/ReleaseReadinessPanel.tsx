'use client';

import { useCallback, useEffect, useState } from 'react';
import {
  AlertTriangle,
  CheckCircle2,
  ClipboardCheck,
  Clock,
  Cpu,
  Laptop,
  RefreshCw,
  ShieldAlert,
  Smartphone,
} from 'lucide-react';
import { AdminApiError, apiFetch } from '@/lib/api-client';
import { formatDateTime } from '@/lib/formatters';
import { ErrorPanel, LoadingPanel } from '@/components/ui/StatePanels';

type ReadinessState =
  | 'verified_production'
  | 'sandbox_only'
  | 'manual_operations'
  | 'owner_action_required'
  | 'unconfigured'
  | 'blocked_external';

interface ReadinessCheckItem {
  id: string;
  category: 'infrastructure' | 'integrations' | 'signing_and_domains' | 'platforms';
  label: string;
  state: ReadinessState;
  summary: string;
  actionRequired: string | null;
}

interface PlatformArtifactReadiness {
  platform: 'android_apk' | 'android_aab' | 'windows' | 'linux' | 'macos' | 'ios';
  label: string;
  workflowFile: string;
  state: ReadinessState;
  detail: string;
  version: string | null;
}

interface ReadinessPayload {
  generatedAt: string;
  checks: ReadinessCheckItem[];
  platforms: PlatformArtifactReadiness[];
  ownerChecklist: Array<{
    id: string;
    label: string;
    state: ReadinessState;
    action: string;
  }>;
}

function stateBadge(state: ReadinessState): { label: string; className: string } {
  switch (state) {
    case 'verified_production':
      return {
        label: 'Verified Active',
        className: 'bg-emerald-500/15 text-emerald-700 dark:text-emerald-300 border-emerald-500/30',
      };
    case 'sandbox_only':
      return {
        label: 'Sandbox Test Only',
        className: 'bg-amber-500/15 text-amber-800 dark:text-amber-300 border-amber-500/30',
      };
    case 'manual_operations':
      return {
        label: 'Manual Settlement',
        className: 'bg-blue-500/15 text-blue-700 dark:text-blue-300 border-blue-500/30',
      };
    case 'owner_action_required':
      return {
        label: 'Owner Action Required',
        className: 'bg-amber-500/15 text-amber-800 dark:text-amber-300 border-amber-500/30',
      };
    case 'blocked_external':
      return {
        label: 'External Signing / Runner',
        className: 'bg-rose-500/15 text-rose-700 dark:text-rose-300 border-rose-500/30',
      };
    case 'unconfigured':
    default:
      return {
        label: 'Not Configured',
        className: 'bg-slate-500/15 text-slate-700 dark:text-slate-300 border-slate-500/30',
      };
  }
}

export function ReleaseReadinessPanel() {
  const [data, setData] = useState<ReadinessPayload | null>(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);

  const loadReadiness = useCallback(async () => {
    setLoading(true);
    setError(null);
    try {
      const res = await apiFetch<ReadinessPayload>('/api/admin/releases/readiness');
      setData(res);
    } catch (err) {
      setError(err instanceof AdminApiError ? err.message : 'Failed inspecting production release readiness.');
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    void loadReadiness();
  }, [loadReadiness]);

  if (loading) return <LoadingPanel />;
  if (error || !data) {
    return <ErrorPanel message={error || 'Unable to load launch readiness matrix.'} onRetry={() => void loadReadiness()} />;
  }

  return (
    <div className="space-y-6">
      <div
        className="rounded-xl border p-4 flex flex-wrap items-center justify-between gap-3"
        style={{ backgroundColor: 'var(--bg-surface)', borderColor: 'var(--border-subtle)' }}
      >
        <div className="flex items-center gap-2.5 text-xs">
          <Cpu className="h-4 w-4 text-blue-600 shrink-0" />
          <div>
            <p className="font-semibold">Live Runtime &amp; Launch Readiness Telemetry</p>
            <p style={{ color: 'var(--text-muted)' }}>
              Verified at {formatDateTime(data.generatedAt)} · Sandbox &amp; unconfigured gateways never report green.
            </p>
          </div>
        </div>
        <button
          type="button"
          onClick={() => void loadReadiness()}
          className="inline-flex items-center gap-1.5 rounded-lg border px-3 py-1.5 text-xs font-semibold hover:bg-slate-50 dark:hover:bg-slate-800/50"
          style={{ borderColor: 'var(--border-subtle)' }}
        >
          <RefreshCw className="h-3.5 w-3.5" />
          <span>Re-verify Environment</span>
        </button>
      </div>

      {/* Multi-Platform Delivery Pipeline */}
      <div
        className="rounded-xl border p-5 space-y-4"
        style={{ backgroundColor: 'var(--bg-surface)', borderColor: 'var(--border-subtle)' }}
      >
        <div className="flex items-center gap-2">
          <Laptop className="h-4 w-4 text-blue-600" />
          <h2 className="text-sm font-semibold">Multi-Platform Distribution Targets</h2>
        </div>

        <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-3">
          {data.platforms.map((plat) => {
            const badge = stateBadge(plat.state);
            return (
              <div
                key={plat.platform}
                className="rounded-xl border p-4 space-y-2"
                style={{ backgroundColor: 'var(--bg-canvas)', borderColor: 'var(--border-subtle)' }}
              >
                <div className="flex items-start justify-between gap-2">
                  <div className="flex items-center gap-2 min-w-0">
                    <Smartphone className="h-4 w-4 shrink-0 text-blue-600" />
                    <span className="text-xs font-semibold truncate">{plat.label}</span>
                  </div>
                  <span className={`inline-flex shrink-0 rounded-full border px-2 py-0.5 text-[10px] font-semibold ${badge.className}`}>
                    {badge.label}
                  </span>
                </div>
                <p className="text-xs leading-relaxed" style={{ color: 'var(--text-secondary)' }}>
                  {plat.detail}
                </p>
                <div className="flex items-center justify-between text-[11px] font-mono-code pt-1" style={{ color: 'var(--text-muted)' }}>
                  <span className="truncate">{plat.workflowFile}</span>
                  {plat.version && <span className="font-semibold text-emerald-600 dark:text-emerald-400">{plat.version}</span>}
                </div>
              </div>
            );
          })}
        </div>
      </div>

      {/* Infrastructure & External Integration Status */}
      <div
        className="rounded-xl border p-5 space-y-4"
        style={{ backgroundColor: 'var(--bg-surface)', borderColor: 'var(--border-subtle)' }}
      >
        <div className="flex items-center gap-2">
          <ShieldAlert className="h-4 w-4 text-blue-600" />
          <h2 className="text-sm font-semibold">Infrastructure &amp; Integration Verification Matrix</h2>
        </div>

        <div className="grid grid-cols-1 md:grid-cols-2 gap-3">
          {data.checks.map((item) => {
            const badge = stateBadge(item.state);
            return (
              <div
                key={item.id}
                className="rounded-xl border p-4 space-y-2"
                style={{ backgroundColor: 'var(--bg-canvas)', borderColor: 'var(--border-subtle)' }}
              >
                <div className="flex items-start justify-between gap-2">
                  <span className="text-xs font-semibold">{item.label}</span>
                  <span className={`inline-flex shrink-0 rounded-full border px-2 py-0.5 text-[10px] font-semibold ${badge.className}`}>
                    {badge.label}
                  </span>
                </div>
                <p className="text-xs leading-relaxed" style={{ color: 'var(--text-secondary)' }}>
                  {item.summary}
                </p>
                {item.actionRequired && (
                  <p className="text-[11px] flex items-start gap-1.5 text-amber-700 dark:text-amber-300 pt-1">
                    <AlertTriangle className="h-3.5 w-3.5 shrink-0 mt-0.5" />
                    <span>{item.actionRequired}</span>
                  </p>
                )}
              </div>
            );
          })}
        </div>
      </div>

      {/* Pending Owner Actions Before Commercial Launch */}
      <div
        className="rounded-xl border p-5 space-y-3"
        style={{ backgroundColor: 'var(--bg-surface)', borderColor: 'var(--border-subtle)' }}
      >
        <div className="flex items-center justify-between gap-2">
          <div className="flex items-center gap-2">
            <ClipboardCheck className="h-4 w-4 text-amber-600" />
            <h2 className="text-sm font-semibold">
              Pending Owner Pre-Launch Checklist ({data.ownerChecklist.length})
            </h2>
          </div>
          {data.ownerChecklist.length === 0 && (
            <span className="inline-flex items-center gap-1 text-xs font-semibold text-emerald-600">
              <CheckCircle2 className="h-4 w-4" /> All checks verified
            </span>
          )}
        </div>

        {data.ownerChecklist.length > 0 && (
          <div className="divide-y" style={{ borderColor: 'var(--border-subtle)' }}>
            {data.ownerChecklist.map((task) => (
              <div key={task.id} className="py-2.5 flex items-start gap-2.5 text-xs">
                <Clock className="h-4 w-4 text-amber-600 shrink-0 mt-0.5" />
                <div>
                  <p className="font-semibold">{task.label}</p>
                  <p style={{ color: 'var(--text-secondary)' }}>{task.action}</p>
                </div>
              </div>
            ))}
          </div>
        )}
      </div>
    </div>
  );
}
