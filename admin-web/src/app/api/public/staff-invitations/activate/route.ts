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
      return NextResponse.json(
        { error: 'Verified email required for staff onboarding.' },
        { status: 401 }
      );
    }

    const cfg = getServerEnvConfig();
    const db = createClient(cfg.supabaseUrl, cfg.supabaseServiceRoleKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    });

    const { data: invitation, error: invitationError } = await db
      .from('staff_invitations')
      .select('invitation_id, email')
      .eq('token_hash', hashToken(input.token))
      .maybeSingle();

    if (invitationError || !invitation) {
      return NextResponse.json({ error: 'Staff invitation not found.' }, { status: 404 });
    }
    if (String(invitation.email).toLowerCase() !== verified.email.toLowerCase()) {
      return NextResponse.json(
        { error: 'Signed-in Firebase account email must match invited staff email.' },
        { status: 403 }
      );
    }

    const { data, error } = await db.rpc('activate_staff_invitation', {
      p_invitation_id: invitation.invitation_id,
      p_user_id: verified.uid,
      p_email: verified.email,
    });

    if (error) {
      const status = /already used|already has|expired|invalid/i.test(error.message) ? 409 : 400;
      return NextResponse.json(
        { error: status === 409 ? 'Invitation is expired, already used, or the account already has a staff profile.' : 'Unable to complete staff onboarding.' },
        { status }
      );
    }

    const profile = Array.isArray(data) ? data[0] : data;
    if (!profile || typeof profile !== 'object') {
      return NextResponse.json({ error: 'Staff onboarding did not return an employee profile.' }, { status: 500 });
    }

    return NextResponse.json({
      activated: true,
      employeeCode: profile.employee_code,
      staffRole: profile.staff_role,
      designation: profile.designation,
      employeeCategory: profile.employee_category,
    });
  } catch (err) {
    if (err instanceof z.ZodError) {
      return NextResponse.json(
        { error: err.issues[0]?.message || 'Invalid activation payload' },
        { status: 400 }
      );
    }
    return NextResponse.json({ error: 'Unable to complete staff onboarding.' }, { status: 401 });
  }
}
