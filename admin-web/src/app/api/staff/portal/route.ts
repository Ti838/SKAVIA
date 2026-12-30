import { createClient } from '@supabase/supabase-js';
import { NextResponse } from 'next/server';
import { z } from 'zod';
import { AuthorizationError } from '@/server/auth/rbac';
import { resolveVerifiedStaffSession } from '@/server/auth/staff-session';
import { getServerEnvConfig } from '@/server/config/env';

function getServiceDb() {
  const cfg = getServerEnvConfig();
  return createClient(cfg.supabaseUrl, cfg.supabaseServiceRoleKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });
}

export async function GET() {
  try {
    const staff = await resolveVerifiedStaffSession();
    if (!staff.permissionKeys.includes('staff.self')) {
      throw new AuthorizationError(
        'STAFF_SELF_PERMISSION_REQUIRED',
        'Staff self-service permission is not assigned to this account.',
        403
      );
    }
    const db = getServiceDb();

    const [attRes, leaveRes, schedRes, taskRes, annRes] = await Promise.all([
      db
        .from('staff_attendance')
        .select('attendance_id, work_date, check_in_at, check_out_at, status, notes')
        .eq('staff_id', staff.staffId)
        .order('work_date', { ascending: false })
        .limit(30),
      db
        .from('staff_leave_requests')
        .select('leave_id, leave_type, start_date, end_date, reason, status, decision_notes, created_at')
        .eq('staff_id', staff.staffId)
        .order('created_at', { ascending: false })
        .limit(30),
      db
        .from('staff_schedules')
        .select('schedule_id, shift_date, start_time, end_time, location, notes')
        .eq('staff_id', staff.staffId)
        .order('shift_date', { ascending: false })
        .limit(30),
      db
        .from('staff_tasks')
        .select('staff_task_id, title, description, priority, status, due_at, completed_at, created_at')
        .eq('staff_id', staff.staffId)
        .order('created_at', { ascending: false })
        .limit(40),
      db
        .from('internal_announcements')
        .select('announcement_id, title, body, priority, department_id, created_at')
        .eq('is_active', true)
        .order('created_at', { ascending: false })
        .limit(20),
    ]);

    return NextResponse.json({
      profile: staff,
      attendance: attRes.data ?? [],
      leaveRequests: leaveRes.data ?? [],
      schedules: schedRes.data ?? [],
      tasks: taskRes.data ?? [],
      announcements: (annRes.data ?? []).filter(
        (a) => !a.department_id || a.department_id === staff.departmentId
      ),
    });
  } catch (err) {
    if (err instanceof AuthorizationError) {
      return NextResponse.json({ error: err.message }, { status: err.statusCode });
    }
    return NextResponse.json({ error: 'Unable to load staff portal' }, { status: 500 });
  }
}

const StaffActionSchema = z.discriminatedUnion('action', [
  z.object({
    action: z.literal('check_in'),
    status: z.enum(['Present', 'Remote', 'HalfDay']).default('Present'),
    notes: z.string().trim().max(300).optional(),
  }),
  z.object({
    action: z.literal('check_out'),
  }),
  z.object({
    action: z.literal('submit_leave'),
    leaveType: z.enum(['Annual', 'Sick', 'Casual', 'Unpaid']),
    startDate: z.string().regex(/^\d{4}-\d{2}-\d{2}$/),
    endDate: z.string().regex(/^\d{4}-\d{2}-\d{2}$/),
    reason: z.string().trim().min(5).max(1000),
  }),
  z.object({
    action: z.literal('update_task'),
    taskId: z.guid(),
    status: z.enum(['Pending', 'InProgress', 'Completed']),
  }),
]);

export async function POST(req: Request) {
  try {
    const staff = await resolveVerifiedStaffSession();
    if (!staff.permissionKeys.includes('staff.self')) {
      throw new AuthorizationError(
        'STAFF_SELF_PERMISSION_REQUIRED',
        'Staff self-service permission is not assigned to this account.',
        403
      );
    }
    const input = StaffActionSchema.parse(await req.json());
    const db = getServiceDb();
    const today = new Date().toISOString().slice(0, 10);
    const now = new Date().toISOString();

    if (input.action === 'check_in') {
      // Insert, not upsert: the first check-in of the day is the record.
      const { error } = await db.from('staff_attendance').insert({
        staff_id: staff.staffId,
        work_date: today,
        check_in_at: now,
        status: input.status,
        notes: input.notes ?? null,
      });
      if (error?.code === '23505') {
        return NextResponse.json({ error: 'You have already checked in today.' }, { status: 409 });
      }
      if (error) return NextResponse.json({ error: error.message }, { status: 400 });
      return NextResponse.json({ checkedIn: true, workDate: today });
    }

    if (input.action === 'check_out') {
      const { data, error } = await db
        .from('staff_attendance')
        .update({ check_out_at: now })
        .eq('staff_id', staff.staffId)
        .eq('work_date', today)
        .is('check_out_at', null)
        .select('attendance_id');
      if (error) return NextResponse.json({ error: error.message }, { status: 400 });
      if (!data?.length) {
        return NextResponse.json(
          { error: 'There is no open check-in for today. Check in first, or you have already checked out.' },
          { status: 409 }
        );
      }
      return NextResponse.json({ checkedOut: true, workDate: today });
    }

    if (input.action === 'submit_leave') {
      if (input.endDate < input.startDate) {
        return NextResponse.json({ error: 'Leave end date cannot precede start date.' }, { status: 400 });
      }
      const { data, error } = await db
        .from('staff_leave_requests')
        .insert({
          staff_id: staff.staffId,
          leave_type: input.leaveType,
          start_date: input.startDate,
          end_date: input.endDate,
          reason: input.reason,
          status: 'Pending',
        })
        .select('leave_id, status')
        .single();
      if (error || !data) {
        return NextResponse.json({ error: error?.message || 'Unable to submit leave' }, { status: 400 });
      }
      return NextResponse.json({ leaveRequest: data }, { status: 201 });
    }

    const { error: taskErr } = await db
      .from('staff_tasks')
      .update({
        status: input.status,
        completed_at: input.status === 'Completed' ? now : null,
        updated_at: now,
      })
      .eq('staff_task_id', input.taskId)
      .eq('staff_id', staff.staffId);
    if (taskErr) return NextResponse.json({ error: taskErr.message }, { status: 400 });
    return NextResponse.json({ updatedTaskId: input.taskId, status: input.status });
  } catch (err) {
    if (err instanceof AuthorizationError) {
      return NextResponse.json({ error: err.message }, { status: err.statusCode });
    }
    if (err instanceof z.ZodError) {
      return NextResponse.json({ error: err.issues[0]?.message || 'Invalid staff action' }, { status: 400 });
    }
    return NextResponse.json({ error: 'Unable to perform action.' }, { status: 500 });
  }
}
