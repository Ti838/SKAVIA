import { createClient } from '@supabase/supabase-js';
import { NextResponse } from 'next/server';
import { z } from 'zod';
import { hashToken } from '@/server/auth/crypto-tokens';
import { verifyFirebaseIdToken } from '@/server/auth/firebase-jwt';
import { getServerEnvConfig } from '@/server/config/env';

const ActivateStaffSchema = z.object({
  token: z.string().min(24).max(256),
  idToken: z.string().min(20),
  fullName: z.string().trim().min(2).max(150).optional(),
});

export async function POST(req: Request) {
  try {
    const input = ActivateStaffSchema.parse(await req.json());
    const verified = await verifyFirebaseIdToken(input.idToken);
    if (!verified.email || !verified.emailVerified) {
      return NextResponse.json({ error: 'Verified email required for staff onboarding.' }, { status: 401 });
    }

    const cfg = getServerEnvConfig();
    const db = createClient(cfg.supabaseUrl, cfg.supabaseServiceRoleKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    });

    const tokenHash = hashToken(input.token);
    const { data: inv } = await db
      .from('staff_invitations')
      .select('*')
      .eq('token_hash', tokenHash)
      .maybeSingle();

    if (!inv) {
      return NextResponse.json({ error: 'Staff invitation not found.' }, { status: 404 });
    }
    if (String(inv.email).toLowerCase() !== verified.email.toLowerCase()) {
      return NextResponse.json(
        { error: 'Signed-in Firebase account email must match invited staff email.' },
        { status: 403 }
      );
    }

    const now = new Date().toISOString();
    const { data: claimed } = await db
      .from('staff_invitations')
      .update({
        status: 'Activated',
        activated_user_id: verified.uid,
        activated_at: now,
        updated_at: now,
      })
      .eq('invitation_id', inv.invitation_id)
      .in('status', ['Draft', 'Invited', 'Delivered', 'Opened'])
      .gt('expires_at', now)
      .select('invitation_id')
      .maybeSingle();

    if (!claimed) {
      return NextResponse.json(
        { error: 'Invitation has already been activated, revoked, or expired.' },
        { status: 409 }
      );
    }

    await db.from('users').upsert(
      {
        user_id: verified.uid,
        full_name: input.fullName || inv.full_name,
        email: String(inv.email).toLowerCase(),
        status: 'Active',
        account_status: 'active',
        verification_status: 'Verified',
        active_mode: 'staff',
      },
      { onConflict: 'user_id' }
    );

    const { data: roleRow } = await db
      .from('roles')
      .select('role_id')
      .eq('role_name', inv.staff_role)
      .maybeSingle();

    if (roleRow) {
      await db
        .from('user_roles')
        .upsert({ user_id: verified.uid, role_id: roleRow.role_id }, { onConflict: 'user_id,role_id' });
    }

    const { data: staffProfile, error: spErr } = await db
      .from('staff_profiles')
      .upsert(
        {
          user_id: verified.uid,
          department_id: inv.department_id ?? null,
          branch_id: inv.branch_id ?? null,
          designation: inv.designation,
          staff_role: inv.staff_role,
          employment_type: inv.employment_type || 'FullTime',
          employment_status: 'Active',
        },
        { onConflict: 'user_id' }
      )
      .select('staff_id, employee_code, designation, staff_role')
      .single();

    if (spErr || !staffProfile) {
      return NextResponse.json(
        { error: spErr?.message || 'Failed provisioning staff profile.' },
        { status: 500 }
      );
    }

    if (inv.application_id) {
      await db
        .from('job_applications')
        .update({ stage: 'Hired', updated_at: now })
        .eq('application_id', inv.application_id);
    }

    await db.from('audit_logs').insert({
      user_id: verified.uid,
      action: 'hr.staff.activated',
      entity_type: 'staff_profile',
      entity_id: staffProfile.staff_id,
      details: {
        employee_code: staffProfile.employee_code,
        staff_role: inv.staff_role,
        invitation_id: inv.invitation_id,
      },
    });

    return NextResponse.json({
      activated: true,
      employeeCode: staffProfile.employee_code,
      staffRole: staffProfile.staff_role,
    });
  } catch (err) {
    if (err instanceof z.ZodError) {
      return NextResponse.json({ error: err.issues[0]?.message || 'Invalid activation payload' }, { status: 400 });
    }
    return NextResponse.json({ error: 'Unable to complete staff onboarding.' }, { status: 401 });
  }
}
