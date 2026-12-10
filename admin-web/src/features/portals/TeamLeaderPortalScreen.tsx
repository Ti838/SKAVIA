'use client';

import { useCallback, useEffect, useState } from 'react';
import Link from 'next/link';
import { Briefcase, CheckSquare, RefreshCw, Users } from 'lucide-react';
import { getCurrentFirebaseIdToken } from '@/lib/firebase-client';
import { formatBdt } from '@/lib/formatters';
import { useActivePortalRefresh } from '@/lib/use-active-portal-refresh';
import { EmptyPanel } from '@/components/ui/StatePanels';

interface TeamLeaderProject {
  project_id: string;
  title: string;
  description: string | null;
  status: string;
  deadline: string | null;
  total_budget: number;
  branches?: { name?: string } | Array<{ name?: string }> | null;
  project_teams?: Array<{
    team_id: string;
    name: string;
    status: string;
    team_members?: Array<{
      team_member_id: string;
      role_in_team: string;
      is_team_leader: boolean;
      worker_profiles?: { users?: { full_name?: string } | Array<{ full_name?: string }> } | null;
    }>;
  }>;
  tasks?: Array<{
    task_id: string;
    title: string;
    priority: string;
    status: string;
    deadline: string | null;
  }>;
}

export function TeamLeaderPortalScreen() {
  const [projects, setProjects] = useState<TeamLeaderProject[]>([]);
  const [leaderName, setLeaderName] = useState<string>('');
  const [loading, setLoading] = useState(true);
  const [isAuthenticated, setIsAuthenticated] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [updatingTaskId, setUpdatingTaskId] = useState<string | null>(null);

  const loadProjects = useCallback(async (silent = false) => {
    if (!silent) setLoading(true);
    setError(null);
    try {
      const token = await getCurrentFirebaseIdToken();
      if (!token) {
        setIsAuthenticated(false);
        setProjects([]);
        return;
      }
      setIsAuthenticated(true);
      const res = await fetch('/api/public/team-leader', {
        headers: { Authorization: `Bearer ${token}` },
      });
      const data = (await res.json().catch(() => ({}))) as {
        leader?: { full_name?: string };
        projects?: TeamLeaderProject[];
        error?: string;
      };
      if (!res.ok) {
        setError(data.error || 'Failed to load Team Leader portal.');
        setProjects([]);
        return;
      }
      setLeaderName(data.leader?.full_name || '');
      setProjects(data.projects ?? []);
    } catch {
      setError('Network error while loading Team Leader projects.');
    } finally {
      if (!silent) setLoading(false);
    }
  }, []);

  useEffect(() => {
    void loadProjects();
  }, [loadProjects]);
  useActivePortalRefresh(loadProjects);

  async function updateTask(taskId: string, status: 'Pending' | 'InProgress' | 'SubmittedForReview') {
    setUpdatingTaskId(taskId);
    setError(null);
    try {
      const token = await getCurrentFirebaseIdToken();
      if (!token) return;
      const res = await fetch('/api/public/team-leader', {
        method: 'PATCH',
        headers: {
          'Content-Type': 'application/json',
          Authorization: `Bearer ${token}`,
        },
        body: JSON.stringify({ taskId, status }),
      });
      if (!res.ok) {
        const body = (await res.json().catch(() => ({}))) as { error?: string };
        throw new Error(body.error || 'Unable to update task');
      }
      await loadProjects();
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Unable to update task status.');
    } finally {
      setUpdatingTaskId(null);
    }
  }

  return (
    <div className="space-y-6">
      <div
        className="p-5 rounded-2xl border flex flex-col sm:flex-row sm:items-center justify-between gap-4"
        style={{ backgroundColor: 'var(--bg-surface)', borderColor: 'var(--border-subtle)' }}
      >
        <div>
          <div className="flex items-center gap-2 mb-1">
            <span className="p-1.5 rounded-lg bg-blue-500/10 text-blue-600 dark:text-blue-400">
              <Briefcase className="h-5 w-5" />
            </span>
            <h1 className="text-xl sm:text-2xl font-bold tracking-tight" style={{ color: 'var(--text-primary)' }}>
              SKAVIA Team Leader Portal
            </h1>
          </div>
          <p className="text-xs sm:text-sm" style={{ color: 'var(--text-secondary)' }}>
            {leaderName
              ? `Signed in as Team Leader: ${leaderName}`
              : 'Manage assigned turnkey project teams, worker allocations, and deliverable submissions.'}
          </p>
        </div>

        <button
          type="button"
          disabled={loading}
          onClick={() => void loadProjects()}
          className="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-xl text-xs font-semibold border"
          style={{ borderColor: 'var(--border-subtle)', color: 'var(--text-primary)' }}
        >
          <RefreshCw className="h-3.5 w-3.5" />
          {loading ? 'Loading...' : 'Refresh'}
        </button>
      </div>

      {!loading && !isAuthenticated && (
        <div
          className="rounded-xl border px-4 py-3 text-xs flex flex-wrap items-center justify-between gap-2"
          style={{ backgroundColor: 'var(--bg-surface)', borderColor: 'var(--border-subtle)', color: 'var(--text-secondary)' }}
        >
          <span>Sign in with your assigned SKAVIA Specialist Team Leader account to manage team deliverables.</span>
          <Link href="/portal-login?target=/team-leader" className="font-semibold text-blue-600 dark:text-sky-400 underline">
            Sign In to Team Leader Portal
          </Link>
        </div>
      )}

      {error && (
        <div className="rounded-xl border border-red-500/30 bg-red-500/10 px-4 py-3 text-xs text-red-700 dark:text-red-300">
          {error}
        </div>
      )}

      {projects.length === 0 ? (
        <div
          className="rounded-2xl border p-6"
          style={{ backgroundColor: 'var(--bg-surface)', borderColor: 'var(--border-subtle)' }}
        >
          <EmptyPanel
            title="No Assigned Team Leadership Projects"
            description="Only projects where you are assigned as an active Team Leader appear in this workspace."
          />
        </div>
      ) : (
        <div className="space-y-4">
          {projects.map((p) => {
            const branchObj = Array.isArray(p.branches) ? p.branches[0] : p.branches;
            const members = (p.project_teams ?? []).flatMap((t) => t.team_members ?? []);
            return (
              <div
                key={p.project_id}
                className="rounded-2xl border p-5 space-y-4"
                style={{ backgroundColor: 'var(--bg-surface)', borderColor: 'var(--border-subtle)' }}
              >
                <div className="flex flex-wrap items-start justify-between gap-2">
                  <div>
                    <p className="font-semibold text-base" style={{ color: 'var(--text-primary)' }}>
                      {p.title}
                    </p>
                    <p className="text-xs" style={{ color: 'var(--text-secondary)' }}>
                      {branchObj?.name || 'SKAVIA Branch'} · Budget {formatBdt(Number(p.total_budget ?? 0))} · Status: {p.status}
                    </p>
                  </div>
                  <span className="inline-flex items-center gap-1 text-xs px-2.5 py-1 rounded-full bg-blue-500/10 text-blue-600 dark:text-blue-400">
                    <Users className="h-3.5 w-3.5" />
                    {members.length} Members
                  </span>
                </div>

                {p.tasks && p.tasks.length > 0 && (
                  <div className="space-y-2">
                    <p className="text-xs font-semibold uppercase tracking-wider" style={{ color: 'var(--text-secondary)' }}>
                      Project Tasks
                    </p>
                    {p.tasks.map((task) => (
                      <div
                        key={task.task_id}
                        className="flex flex-wrap items-center justify-between gap-2 rounded-xl border p-3 text-xs"
                        style={{ borderColor: 'var(--border-subtle)' }}
                      >
                        <div>
                          <span className="font-semibold" style={{ color: 'var(--text-primary)' }}>
                            {task.title}
                          </span>
                          <span className="ml-2 opacity-70">[{task.priority}]</span>
                        </div>
                        <div className="flex items-center gap-2">
                          <span className="font-mono-code px-2 py-0.5 rounded bg-slate-500/10">
                            {task.status}
                          </span>
                          {task.status !== 'SubmittedForReview' && task.status !== 'Completed' && (
                            <button
                              type="button"
                              disabled={updatingTaskId === task.task_id}
                              onClick={() => void updateTask(task.task_id, 'SubmittedForReview')}
                              className="inline-flex items-center gap-1 px-2.5 py-1 rounded-lg bg-blue-600 text-white font-semibold hover:bg-blue-500 disabled:opacity-50"
                            >
                              <CheckSquare className="h-3.5 w-3.5" />
                              Submit for Review
                            </button>
                          )}
                        </div>
                      </div>
                    ))}
                  </div>
                )}
              </div>
            );
          })}
        </div>
      )}
    </div>
  );
}
