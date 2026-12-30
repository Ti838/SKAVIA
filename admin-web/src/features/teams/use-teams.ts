'use client';

import { useCallback, useEffect, useState } from 'react';
import { AdminApiError, apiFetch } from '@/lib/api-client';
import type { ProjectSummaryDto, WorkerDirectoryDto } from '@/lib/types';
import { useAdminSession } from '@/components/shell/SessionProvider';
import { matchesSearch } from '@/components/ui/ListSearch';
import { workerPoolOf } from '@/lib/commission';

/** What TeamsScreen knows and does; the screen itself only lays it out. */
export function useTeams() {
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

  const [workersDenied, setWorkersDenied] = useState(false);

  const [projectQuery, setProjectQuery] = useState('');

  const [workerQuery, setWorkerQuery] = useState('');

  const loadData = useCallback(async () => {
    setLoading(true);
    setError(null);
    try {
      const qs = selectedBranchId ? `?branchId=${encodeURIComponent(selectedBranchId)}` : '';
      const [pRes, wRes] = await Promise.all([
        apiFetch<{ projects: ProjectSummaryDto[] }>(`/api/admin/teams${qs}`),
        apiFetch<{ workers: WorkerDirectoryDto[] }>(`/api/admin/workers${qs}`).catch((err) => {
          if (!(err instanceof AdminApiError) || err.status !== 403) throw err;
          setWorkersDenied(true);
          return { workers: [] as WorkerDirectoryDto[] };
        }),      ]);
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

  const workerPoolBdt = workerPoolOf(activeProject?.total_budget ?? 0);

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

  return {
    projects,
    selectedProjectId,
    setSelectedProjectId,
    teamName,
    setTeamName,
    selectedWorkers,
    leaderId,
    setLeaderId,
    allocationType,
    setAllocationType,
    allocations,
    setAllocations,
    taskTitle,
    setTaskTitle,
    loading,
    submitting,
    error,
    workersDenied,
    projectQuery,
    setProjectQuery,
    workerQuery,
    setWorkerQuery,
    loadData,
    workerPoolBdt,
    distributeEqually,
    toggleWorker,
    allocatedTotal,
    handleTaskStatusChange,
    handleAssembleTeam,
    visibleProjects,
    visibleWorkers,
  };
}
