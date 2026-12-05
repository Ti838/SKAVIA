import { createClient } from '@supabase/supabase-js';
import { NextResponse } from 'next/server';
import { z } from 'zod';
import { verifyFirebaseIdToken } from '@/server/auth/firebase-jwt';
import { getServerEnvConfig } from '@/server/config/env';

function extractBearer(req: Request): string {
  const raw = req.headers.get('authorization') || '';
  return raw.toLowerCase().startsWith('bearer ') ? raw.slice(7).trim() : '';
}

function getServiceDb() {
  const { supabaseUrl, supabaseServiceRoleKey } = getServerEnvConfig();
  return createClient(supabaseUrl, supabaseServiceRoleKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });
}

async function resolveTeamLeaderContext(uid: string) {
  const db = getServiceDb();
  const { data: userRow } = await db
    .from('users')
    .select('user_id, full_name, status, account_status')
    .eq('user_id', uid)
    .maybeSingle();

  if (!userRow || userRow.status !== 'Active' || (userRow.account_status && userRow.account_status !== 'active')) {
    return { error: NextResponse.json({ error: 'Account is inactive or suspended.' }, { status: 403 }) };
  }

  const { data: workerProfile } = await db
    .from('worker_profiles')
    .select('worker_profile_id, title, verification_status')
    .eq('user_id', uid)
    .maybeSingle();

  if (!workerProfile) {
    return {
      error: NextResponse.json(
        { error: 'Team Leader portal is restricted to verified SKAVIA Specialist Team Leaders.' },
        { status: 403 }
      ),
    };
  }

  const { data: leaderMemberships } = await db
    .from('team_members')
    .select('team_id, project_teams(project_id)')
    .eq('worker_profile_id', workerProfile.worker_profile_id)
    .eq('is_team_leader', true);

  const projectIds = Array.from(
    new Set(
      (leaderMemberships ?? [])
        .map((m) => {
          const pt = m.project_teams as { project_id?: string } | { project_id?: string }[] | null;
          return Array.isArray(pt) ? pt[0]?.project_id : pt?.project_id;
        })
        .filter((x): x is string => Boolean(x))
    )
  );

  if (projectIds.length === 0) {
    return {
      error: NextResponse.json(
        { error: 'No active project team leadership assignment found for your account.' },
        { status: 403 }
      ),
    };
  }

  return { db, userRow, workerProfile, projectIds };
}

export async function GET(req: Request) {
  const token = extractBearer(req);
  if (!token) {
    return NextResponse.json({ error: 'Authentication required' }, { status: 401 });
  }

  try {
    const verified = await verifyFirebaseIdToken(token);
    const ctx = await resolveTeamLeaderContext(verified.uid);
    if ('error' in ctx) return ctx.error;

    const { db, userRow, workerProfile, projectIds } = ctx;
    const { data: projects, error } = await db
      .from('projects')
      .select(
        'project_id, title, description, status, deadline, total_budget, branches(name), project_milestones(milestone_id, title, amount, due_date, status), project_teams(team_id, name, status, team_members(team_member_id, role_in_team, is_team_leader, worker_profiles(worker_profile_id, users(full_name)))), tasks(task_id, title, description, priority, status, deadline, assigned_worker_id)'
      )
      .in('project_id', projectIds)
      .order('created_at', { ascending: false });

    if (error) {
      return NextResponse.json({ error: error.message }, { status: 500 });
    }

    return NextResponse.json({
      leader: {
        user_id: userRow.user_id,
        full_name: userRow.full_name,
        worker_profile_id: workerProfile.worker_profile_id,
        title: workerProfile.title,
      },
      projects: projects ?? [],
    });
  } catch {
    return NextResponse.json({ error: 'Unauthorized: invalid or expired session.' }, { status: 401 });
  }
}

const TaskUpdateSchema = z.object({
  taskId: z.string().uuid(),
  status: z.enum(['Pending', 'InProgress', 'SubmittedForReview']),
});

export async function PATCH(req: Request) {
  const token = extractBearer(req);
  if (!token) {
    return NextResponse.json({ error: 'Authentication required' }, { status: 401 });
  }

  try {
    const verified = await verifyFirebaseIdToken(token);
    const ctx = await resolveTeamLeaderContext(verified.uid);
    if ('error' in ctx) return ctx.error;

    const input = TaskUpdateSchema.parse(await req.json());
    const { db, projectIds } = ctx;

    const { data: taskRow } = await db
      .from('tasks')
      .select('task_id, project_id')
      .eq('task_id', input.taskId)
      .maybeSingle();

    if (!taskRow || !projectIds.includes(String(taskRow.project_id))) {
      return NextResponse.json(
        { error: 'Task not found within your assigned Team Leader projects.' },
        { status: 403 }
      );
    }

    const { error: upErr } = await db
      .from('tasks')
      .update({ status: input.status, updated_at: new Date().toISOString() })
      .eq('task_id', input.taskId);

    if (upErr) {
      return NextResponse.json({ error: upErr.message }, { status: 500 });
    }

    return NextResponse.json({ updated: true, taskId: input.taskId, status: input.status });
  } catch (err) {
    if (err instanceof z.ZodError) {
      return NextResponse.json({ error: err.issues[0]?.message || 'Invalid task update' }, { status: 400 });
    }
    return NextResponse.json({ error: 'Unauthorized request.' }, { status: 401 });
  }
}
