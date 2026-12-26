'use client';

import { useCallback, useEffect, useState } from 'react';
import { Briefcase, Users } from 'lucide-react';
import { AdminApiError, apiFetch } from '@/lib/api-client';
import { formatBdt } from '@/lib/formatters';
import type { ProjectSummaryDto, WorkerDirectoryDto } from '@/lib/types';
import { useAdminSession } from '@/components/shell/SessionProvider';
import { StatusBadge } from '@/components/ui/StatusBadge';
import { ListSearch, NoSearchMatch, matchesSearch } from '@/components/ui/ListSearch';
import { EmptyPanel, ErrorPanel, LoadingPanel } from '@/components/ui/StatePanels';

export default function TeamsPage() {
  const { selectedBranchId } = useAdminSession();
  const [projects, setProjects] = useState<ProjectSummaryDto[]>([]);
  const [workers, setWorkers] = useState<WorkerDirectoryDto[]>([]);
  const [selectedProjectId, setSelectedProjectId] = useState('');
  const [teamName, setTeamName] = useState('');
  const [selectedWorkers, setSelectedWorkers] = useState<string[]>([]);
  const [leaderId, setLeaderId] = useState('');
  const [allocationType, setAllocationType] = useState<'PERCENTAGE' | 'FIXED_AMOUNT'>('PERCENTAGE');
  const [allocations, setAllocations] = useState<Record<string, string>>({});
  const [taskTitle, setTaskTitle] = useState('');
  const [loading, setLoading] = useState(true);
  const [submitting, setSubmitting] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [projectQuery, setProjectQuery] = useState('');
  const [workerQuery, setWorkerQuery] = useState('');

  const loadData = useCallback(async () => {
    setLoading(true);
    setError(null);
    try {
      const qs = selectedBranchId ? `?branchId=${encodeURIComponent(selectedBranchId)}` : '';
      const [pRes, wRes] = await Promise.all([
        apiFetch<{ projects: ProjectSummaryDto[] }>(`/api/admin/teams${qs}`),
        apiFetch<{ workers: WorkerDirectoryDto[] }>(`/api/admin/workers${qs}`),
      ]);
      setProjects(pRes.projects);
      setWorkers(wRes.workers);
      setSelectedProjectId((prev) => prev || pRes.projects[0]?.project_id || '');
    } catch (err) {
      setError(err instanceof AdminApiError ? err.message : 'Failed loading turnkey projects.');
    } finally {
      setLoading(false);
    }
  }, [selectedBranchId]);

  useEffect(() => {
    void loadData();
  }, [loadData]);

  const activeProject = projects.find((p) => p.project_id === selectedProjectId);
  const workerPoolBdt = Math.round(Math.max(0, activeProject?.total_budget ?? 0) * 0.85 * 100) / 100;

  function distributeEqually(
    workerIds: string[],
    mode: 'PERCENTAGE' | 'FIXED_AMOUNT' = allocationType,
    poolBdt: number = workerPoolBdt
  ) {
    if (workerIds.length === 0) {
      setAllocations({});
      return;
    }
    const targetTotal = mode === 'PERCENTAGE' ? 100 : poolBdt;
    const base = Math.floor((targetTotal * 100) / workerIds.length) / 100;
    const nextMap: Record<string, string> = {};
    workerIds.forEach((wid, idx) => {
      const val =
        idx === 0
          ? Math.round((targetTotal - base * (workerIds.length - 1)) * 100) / 100
          : base;
      nextMap[wid] = val.toFixed(2);
    });
    setAllocations(nextMap);
  }

  function toggleWorker(workerProfileId: string) {
    setSelectedWorkers((prev) => {
      const next = prev.includes(workerProfileId)
        ? prev.filter((id) => id !== workerProfileId)
        : [...prev, workerProfileId];
      if (!next.includes(leaderId)) {
        setLeaderId(next[0] || '');
      }
      distributeEqually(next);
      return next;
    });
  }

  const allocatedTotal = selectedWorkers.reduce((sum, wid) => {
    const parsed = Number.parseFloat(allocations[wid] || '0');
    return sum + (Number.isFinite(parsed) ? parsed : 0);
  }, 0);

  async function handleTaskStatusChange(
    taskId: string,
    status: 'Assigned' | 'In Progress' | 'Submitted' | 'Verified' | 'Rejected'
  ) {
    setError(null);
    try {
      await apiFetch('/api/admin/teams', {
        method: 'PATCH',
        body: JSON.stringify({ taskId, status }),
      });
      await loadData();
    } catch (err) {
      setError(err instanceof AdminApiError ? err.message : 'Failed updating task status.');
    }
  }

  async function handleAssembleTeam(e: React.FormEvent) {
    e.preventDefault();
    if (!selectedProjectId || selectedWorkers.length === 0) return;
    setSubmitting(true);
    setError(null);
    try {
      await apiFetch('/api/admin/teams', {
        method: 'POST',
        body: JSON.stringify({
          projectId: selectedProjectId,
          teamName: teamName.trim(),
          members: selectedWorkers.map((wid) => ({
            workerProfileId: wid,
            roleInTeam: wid === leaderId ? 'Team Lead' : 'Specialist',
            isTeamLeader: wid === leaderId,
            allocationType,
            allocationValue: Number.parseFloat(allocations[wid] || '0') || 0,
          })),
          initialTasks: taskTitle.trim()
            ? [
                {
                  title: taskTitle.trim(),
                  priority: 'High',
                  assignedWorkerProfileId: leaderId || selectedWorkers[0],
                },
              ]
            : [],
        }),
      });
      setTeamName('');
      setSelectedWorkers([]);
      setAllocations({});
      setTaskTitle('');
      await loadData();
    } catch (err) {
      setError(err instanceof AdminApiError ? err.message : 'Failed assembling project team.');
    } finally {
      setSubmitting(false);
    }
  }

  const visibleProjects = projects.filter((p) =>
    matchesSearch(projectQuery, p.title, p.client_name, p.branch_name, p.status)
  );
  // People already picked stay visible, so a search never hides a selection.
  const visibleWorkers = workers.filter(
    (w) =>
      selectedWorkers.includes(w.worker_profile_id) || matchesSearch(workerQuery, w.full_name, w.title)
  );

  return (
    <div className="space-y-6">
      <div>
        <h1 className="text-2xl font-bold tracking-tight">Projects and teams</h1>
        <p className="text-sm mt-1" style={{ color: 'var(--text-secondary)' }}>
          Build teams for larger projects and set milestones.
        </p>
      </div>

      {error && <ErrorPanel message={error} onRetry={() => void loadData()} />}

      {loading ? (
        <LoadingPanel />
      ) : (
        <div className="grid grid-cols-1 lg:grid-cols-12 gap-6">
          <div className="lg:col-span-7 space-y-4">
            {projects.length > 0 && (
              <ListSearch value={projectQuery} onChange={setProjectQuery} label="Search project or client" />
            )}
            {projects.length > 0 && visibleProjects.length === 0 && <NoSearchMatch query={projectQuery} />}
            {projects.length === 0 ? (
              <EmptyPanel
                title="No turnkey projects found"
                description="Turnkey projects submitted in the Flutter platform appear here for squad assembly."
              />
            ) : (
              visibleProjects.map((p) => (
                <div
                  key={p.project_id}
                  className="rounded-xl border p-5 space-y-3"
                  style={{
                    backgroundColor: 'var(--bg-surface)',
                    borderColor: 'var(--border-subtle)',
                  }}
                >
                  <div className="flex items-start justify-between gap-2">
                    <div>
                      <h2 className="text-base font-semibold flex items-center gap-2">
                        <Briefcase className="h-4 w-4 text-blue-600" />
                        {p.title}
                      </h2>
                      <p className="text-xs mt-0.5" style={{ color: 'var(--text-muted)' }}>
                        Client: {p.client_name} &middot; {p.branch_name || 'Global'} &middot; Budget:{' '}
                        {formatBdt(p.total_budget)}
                      </p>
                    </div>
                    <StatusBadge status={p.status} />
                  </div>

                  {p.teams.map((t) => (
                    <div
                      key={t.team_id}
                      className="rounded-lg border p-3 text-xs space-y-1.5"
                      style={{
                        backgroundColor: 'var(--bg-canvas)',
                        borderColor: 'var(--border-subtle)',
                      }}
                    >
                      <div className="flex items-center justify-between font-semibold">
                        <span className="flex items-center gap-1.5">
                          <Users className="h-3.5 w-3.5 text-blue-600" />
                          Squad: {t.name}
                        </span>
                        <StatusBadge status={t.status} variant="info" />
                      </div>
                      <div className="flex flex-wrap gap-1.5">
                        {t.members.map((m) => (
                          <span
                            key={m.team_member_id}
                            className="rounded-md bg-white/80 dark:bg-[var(--bg-surface-subtle)] border px-2 py-0.5"
                            style={{ borderColor: 'var(--border-subtle)' }}
                          >
                            {m.worker_name} ({m.is_team_leader ? 'Lead' : m.role_in_team})
                            {typeof m.allocation_value === 'number' && m.allocation_value > 0 && (
                              <span className="ml-1 font-semibold text-blue-600">
                                {m.allocation_type === 'FIXED_AMOUNT'
                                  ? `· ${formatBdt(m.allocation_value)}`
                                  : `· ${m.allocation_value}%`}
                              </span>
                            )}
                          </span>
                        ))}
                      </div>
                    </div>
                  ))}

                  {p.tasks.length > 0 && (
                    <div className="space-y-1.5 pt-1">
                      <p className="text-[11px] font-semibold uppercase" style={{ color: 'var(--text-muted)' }}>
                        Tracked Tasks ({p.tasks.length})
                      </p>
                      <div className="space-y-1.5">
                        {p.tasks.map((task) => (
                          <div
                            key={task.task_id}
                            className="flex flex-wrap items-center justify-between gap-2 rounded-lg border px-2.5 py-1.5 text-xs"
                            style={{ backgroundColor: 'var(--bg-canvas)', borderColor: 'var(--border-subtle)' }}
                          >
                            <span className="font-medium truncate max-w-[260px]">
                              {task.title} ({task.priority})
                            </span>
                            <div className="flex items-center gap-2">
                              <StatusBadge status={task.status} />
                              <select
                                aria-label={`Task status for ${task.title}`}
                                value={
                                  (['Assigned', 'In Progress', 'Submitted', 'Verified', 'Rejected'].includes(task.status)
                                    ? task.status
                                    : 'Assigned') as string
                                }
                                onChange={(e) =>
                                  void handleTaskStatusChange(
                                    task.task_id,
                                    e.target.value as 'Assigned' | 'In Progress' | 'Submitted' | 'Verified' | 'Rejected'
                                  )
                                }
                                className="rounded border px-2 py-0.5 text-[11px]"
                                style={{ backgroundColor: 'var(--bg-surface)', borderColor: 'var(--border-subtle)' }}
                              >
                                <option value="Assigned">Assigned</option>
                                <option value="In Progress">In Progress</option>
                                <option value="Submitted">Submitted</option>
                                <option value="Verified">Verified</option>
                                <option value="Rejected">Rejected</option>
                              </select>
                            </div>
                          </div>
                        ))}
                      </div>
                    </div>
                  )}
                </div>
              ))
            )}
          </div>

          <form
            onSubmit={handleAssembleTeam}
            className="lg:col-span-5 rounded-xl border p-5 space-y-4 h-fit"
            style={{
              backgroundColor: 'var(--bg-surface)',
              borderColor: 'var(--border-subtle)',
            }}
          >
            <h2 className="text-base font-semibold">Assemble Delivery Squad</h2>

            <div>
              <label className="block text-xs font-semibold uppercase mb-1">Target Project</label>
              <select
                required
                value={selectedProjectId}
                onChange={(e) => setSelectedProjectId(e.target.value)}
                className="w-full rounded-lg border px-3 py-2 text-sm"
                style={{ backgroundColor: 'var(--bg-canvas)', borderColor: 'var(--border-subtle)' }}
              >
                <option value="">Select project...</option>
                {projects.map((p) => (
                  <option key={p.project_id} value={p.project_id}>
                    {p.title}
                  </option>
                ))}
              </select>
            </div>

            <div>
              <label className="block text-xs font-semibold uppercase mb-1">Team Name</label>
              <input
                type="text"
                required
                minLength={3}
                value={teamName}
                onChange={(e) => setTeamName(e.target.value)}
                placeholder="e.g. Dhaka HVAC Rapid Squad"
                className="w-full rounded-lg border px-3 py-2 text-sm"
                style={{ backgroundColor: 'var(--bg-canvas)', borderColor: 'var(--border-subtle)' }}
              />
            </div>

            <div>
              <div className="flex items-center justify-between mb-1.5">
                <label className="block text-xs font-semibold uppercase">
                  Select Specialists ({selectedWorkers.length} selected)
                </label>
                {selectedWorkers.length > 0 && (
                  <button
                    type="button"
                    onClick={() => distributeEqually(selectedWorkers)}
                    className="text-xs font-semibold text-blue-600 hover:underline"
                  >
                    Split Equally
                  </button>
                )}
              </div>
              <div className="flex items-center gap-2 mb-2 text-xs">
                <span style={{ color: 'var(--text-muted)' }}>85% Pool Split:</span>
                <button
                  type="button"
                  onClick={() => {
                    setAllocationType('PERCENTAGE');
                    distributeEqually(selectedWorkers, 'PERCENTAGE', workerPoolBdt);
                  }}
                  className={`rounded-md border px-2 py-0.5 font-semibold ${
                    allocationType === 'PERCENTAGE' ? 'bg-blue-600 text-white border-blue-600' : ''
                  }`}
                >
                  % of Pool
                </button>
                <button
                  type="button"
                  onClick={() => {
                    setAllocationType('FIXED_AMOUNT');
                    distributeEqually(selectedWorkers, 'FIXED_AMOUNT', workerPoolBdt);
                  }}
                  disabled={workerPoolBdt <= 0}
                  className={`rounded-md border px-2 py-0.5 font-semibold disabled:opacity-40 ${
                    allocationType === 'FIXED_AMOUNT' ? 'bg-blue-600 text-white border-blue-600' : ''
                  }`}
                >
                  Fixed (৳{workerPoolBdt.toFixed(0)})
                </button>
              </div>
              <div className="mb-2">
                <ListSearch value={workerQuery} onChange={setWorkerQuery} label="Search specialists" />
              </div>
              <div
                className="max-h-52 overflow-y-auto rounded-lg border divide-y"
                style={{ borderColor: 'var(--border-subtle)' }}
              >
                {visibleWorkers.length === 0 && workerQuery.trim() !== '' && (
                  <NoSearchMatch query={workerQuery} />
                )}
                {visibleWorkers.map((w) => {
                  const checked = selectedWorkers.includes(w.worker_profile_id);
                  return (
                    <div
                      key={w.worker_profile_id}
                      className="flex items-center justify-between gap-2 px-3 py-2 text-xs"
                    >
                      <label className="flex items-center gap-2 cursor-pointer flex-1 min-w-0">
                        <input
                          type="checkbox"
                          checked={checked}
                          onChange={() => toggleWorker(w.worker_profile_id)}
                        />
                        <span className="truncate">
                          {w.full_name} ({w.title})
                        </span>
                      </label>
                      {checked && (
                        <div className="flex items-center gap-2 shrink-0">
                          <input
                            type="number"
                            step="0.01"
                            min="0"
                            value={allocations[w.worker_profile_id] ?? ''}
                            onChange={(e) =>
                              setAllocations((prev) => ({
                                ...prev,
                                [w.worker_profile_id]: e.target.value,
                              }))
                            }
                            aria-label={`Pool share for ${w.full_name}`}
                            className="w-20 rounded border px-1.5 py-0.5 text-right text-xs"
                            style={{
                              backgroundColor: 'var(--bg-canvas)',
                              borderColor: 'var(--border-subtle)',
                            }}
                          />
                          <span style={{ color: 'var(--text-muted)' }}>
                            {allocationType === 'PERCENTAGE' ? '%' : '৳'}
                          </span>
                          <input
                            type="radio"
                            name="teamLeader"
                            checked={leaderId === w.worker_profile_id}
                            onChange={() => setLeaderId(w.worker_profile_id)}
                            title="Set as Team Leader"
                          />
                        </div>
                      )}
                    </div>
                  );
                })}
              </div>
              {selectedWorkers.length > 0 && (
                <p className="text-xs mt-1.5" style={{ color: 'var(--text-muted)' }}>
                  Allocated Total:{' '}
                  <strong className="text-slate-900 dark:text-white">
                    {allocationType === 'PERCENTAGE'
                      ? `${allocatedTotal.toFixed(2)}% / 100.00%`
                      : `${formatBdt(allocatedTotal)} / ${formatBdt(workerPoolBdt)}`}
                  </strong>
                </p>
              )}
            </div>

            <div>
              <label className="block text-xs font-semibold uppercase mb-1">
                Initial Milestone Task (Optional)
              </label>
              <input
                type="text"
                value={taskTitle}
                onChange={(e) => setTaskTitle(e.target.value)}
                placeholder="e.g. Site safety inspection & BOM signoff"
                className="w-full rounded-lg border px-3 py-2 text-sm"
                style={{ backgroundColor: 'var(--bg-canvas)', borderColor: 'var(--border-subtle)' }}
              />
            </div>

            <button
              type="submit"
              disabled={submitting || !selectedProjectId || selectedWorkers.length === 0}
              className="w-full rounded-lg px-4 py-2.5 text-xs font-semibold text-white disabled:opacity-50"
              style={{ backgroundColor: 'var(--brand-primary)', color: 'var(--on-brand-primary)' }}
            >
              {submitting ? 'Persisting Squad...' : 'Confirm & Assemble Team'}
            </button>
          </form>
        </div>
      )}
    </div>
  );
}

