import type { ProjectSummaryItem } from '../repository';
import { mustSucceed } from '../must-succeed';
import { firstJoined, type StoreDbClient } from './base';

/** Projects and the teams put together for them. */
export class ProjectsStore {
  constructor(private readonly db: StoreDbClient) {}

  async listProjects(
    branchFilter: string[] | null,
    projectId?: string
  ): Promise<ProjectSummaryItem[]> {
    let q = this.db
      .from('projects')
      .select(
        'project_id, client_id, branch_id, title, description, status, deadline, total_budget, created_at, users(full_name), branches(name), teams(team_id, name, status, team_members(team_member_id, worker_profile_id, role_in_team, is_team_leader, allocation_type, allocation_value, worker_profiles(users(full_name)))), tasks(task_id, title, status, priority, deadline)'
      )
      .order('created_at', { ascending: false })
      .limit(100);

    if (branchFilter) q = q.in('branch_id', branchFilter);
    if (projectId) q = q.eq('project_id', projectId);
    const { data, error } = await q;
    if (error) throw new Error(`Failed reading projects: ${error.message}`);

    return (data ?? []).map((p) => {
      const u = firstJoined(p.users);
      const b = firstJoined(p.branches);
      return {
        project_id: p.project_id,
        client_id: p.client_id,
        client_name: u?.full_name ?? 'Enterprise Client',
        branch_id: p.branch_id ?? null,
        branch_name: b?.name ?? null,
        title: p.title,
        description: p.description ?? null,
        status: p.status,
        deadline: p.deadline ?? null,
        total_budget: Number(p.total_budget ?? 0),
        teams: ((p.teams ?? []) as Array<Record<string, unknown>>).map((t) => ({
          team_id: String(t.team_id),
          name: String(t.name),
          status: String(t.status),
          members: ((t.team_members as Array<Record<string, unknown>>) ?? []).map((m) => {
            const wp = Array.isArray(m.worker_profiles) ? m.worker_profiles[0] : m.worker_profiles;
            const wu =
              wp && Array.isArray((wp as Record<string, unknown>).users)
                ? ((wp as Record<string, unknown>).users as Array<{ full_name?: string }>)[0]
                : (wp as { users?: { full_name?: string } } | null)?.users;
            return {
              team_member_id: String(m.team_member_id),
              worker_profile_id: String(m.worker_profile_id),
              worker_name: wu?.full_name ?? 'Specialist',
              role_in_team: String(m.role_in_team),
              is_team_leader: Boolean(m.is_team_leader),
              allocation_type:
                m.allocation_type === 'FIXED_AMOUNT' ? 'FIXED_AMOUNT' : 'PERCENTAGE',
              allocation_value: Number(m.allocation_value ?? 0),
            };
          }),
        })),
        tasks: ((p.tasks ?? []) as Array<Record<string, unknown>>).map((tk) => ({
          task_id: String(tk.task_id),
          title: String(tk.title),
          status: String(tk.status),
          priority: String(tk.priority),
          deadline: tk.deadline ? String(tk.deadline) : null,
        })),
      };
    });
  }

  async assembleProjectTeam(input: {
    projectId: string;
    teamName: string;
    actorUserId?: string;
    expectedPoolBdt?: number;
    members: Array<{
      workerProfileId: string;
      roleInTeam: string;
      isTeamLeader: boolean;
      allocationType?: 'PERCENTAGE' | 'FIXED_AMOUNT';
      allocationValue?: number;
    }>;
    initialTasks: Array<{
      title: string;
      description?: string;
      priority: 'Low' | 'Medium' | 'High';
      deadline?: string;
      assignedWorkerProfileId?: string;
    }>;
  }): Promise<ProjectSummaryItem> {
    const { data: team, error: teamErr } = await this.db
      .from('teams')
      .insert({ project_id: input.projectId, name: input.teamName, status: 'Active' })
      .select('team_id')
      .single();
    if (teamErr || !team) throw new Error(`Failed creating team: ${teamErr?.message ?? 'unknown'}`);

    // The database has no transaction across these writes, so undo them on any failure.
    const taskIds: string[] = [];
    try {
    const memberRows = input.members.map((m) => ({
      team_id: team.team_id,
      worker_profile_id: m.workerProfileId,
      role_in_team: m.roleInTeam,
      is_team_leader: m.isTeamLeader,
      allocation_type: m.allocationType ?? 'PERCENTAGE',
      allocation_value: Number(m.allocationValue ?? 0),
    }));

    const { data: insertedMembers, error: memErr } = await this.db
      .from('team_members')
      .insert(memberRows)
      .select('team_member_id, worker_profile_id');
    if (memErr) throw new Error(`Failed adding team members: ${memErr.message}`);

    const memberMap = new Map<string, string>();
    for (const row of insertedMembers ?? []) {
      memberMap.set(row.worker_profile_id, row.team_member_id);
    }

    if (input.actorUserId && insertedMembers && insertedMembers.length > 0) {
      const rpcAllocations = input.members.map((m) => ({
        worker_profile_id: m.workerProfileId,
        allocation_type: m.allocationType ?? 'PERCENTAGE',
        allocation_value: Number(m.allocationValue ?? 0),
      }));
      const { error: allocErr } = await this.db.rpc('set_team_member_allocations', {
        p_team_id: team.team_id,
        p_allocations: rpcAllocations,
        p_actor_user_id: input.actorUserId,
        p_expected_pool_bdt: input.expectedPoolBdt ?? null,
      });
      if (allocErr) {
        throw new Error(`Failed verifying worker pool allocations: ${allocErr.message}`);
      }
    }

    if (input.initialTasks.length > 0) {
      const taskRows = input.initialTasks.map((t) => ({
        project_id: input.projectId,
        assigned_team_member_id: t.assignedWorkerProfileId
          ? memberMap.get(t.assignedWorkerProfileId) ?? null
          : null,
        title: t.title,
        description: t.description ?? null,
        priority: t.priority,
        deadline: t.deadline ?? null,
        status: 'Assigned',
      }));
      const { data: tasks, error: taskErr } = await this.db.from('tasks').insert(taskRows).select('task_id');
      if (taskErr) throw new Error(`Failed inserting project tasks: ${taskErr.message}`);
      taskIds.push(...(tasks ?? []).map((t) => String(t.task_id)));
    }

    await mustSucceed(this.db
      .from('projects')
      .update({ status: 'Team Formed', updated_at: new Date().toISOString() })
      .eq('project_id', input.projectId), 'The project status was not updated, so the team was not saved');
    } catch (err) {
      if (taskIds.length > 0) await this.db.from('tasks').delete().in('task_id', taskIds);
      // Deleting the new team also deletes its members.
      await this.db.from('teams').delete().eq('team_id', team.team_id);
      throw err;
    }
    const projects = await this.listProjects(null, input.projectId);
    const updated = projects[0];
    if (!updated) throw new Error('Project not found after team assembly');
    return updated;
  }
}
