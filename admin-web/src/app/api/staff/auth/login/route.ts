import { createClient } from '@supabase/supabase-js';
import { NextResponse } from 'next/server';
import { z } from 'zod';
import { verifyFirebaseIdToken } from '@/server/auth/firebase-jwt';
import { issueStaffSessionCookieToken, STAFF_SESSION_COOKIE } from '@/server/auth/staff-session';
import { getServerEnvConfig } from '@/server/config/env';

const StaffLoginSchema = z.object({
  idToken: z.string().min(20),
});

export async function POST(req: Request) {
  try {
    const input = StaffLoginSchema.parse(await req.json());
    const verified = await verifyFirebaseIdToken(input.idToken);

    const cfg = getServerEnvConfig();
    const db = createClient(cfg.supabaseUrl, cfg.supabaseServiceRoleKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    });

    const { data: staff } = await db
      .from('staff_profiles')
      .select(
        'staff_id, user_id, employee_code, designation, staff_role, employee_category, employment_status, users!staff_profiles_user_id_fkey(full_name, status, account_status)'
      )
      .eq('user_id', verified.uid)
      .maybeSingle();

    if (!staff) {
      return NextResponse.json(
        {
          error: verified.email
            ? `${verified.email} is not registered as staff. Use the account your invitation was sent to, and open the invitation link first if you have not yet.`
            : 'This account is not registered as staff.',
        },
        { status: 403 }
      );
    }

    const userRel = staff.users as
      | { full_name?: string; status?: string; account_status?: string }
      | Array<{ full_name?: string; status?: string; account_status?: string }>
      | null;
    const u = Array.isArray(userRel) ? userRel[0] : userRel;

    if (
      !u ||
      u.status !== 'Active' ||
      (u.account_status && u.account_status !== 'active') ||
      staff.employment_status === 'Terminated' ||
      staff.employment_status === 'Suspended'
    ) {
      return NextResponse.json(
        { error: 'Staff employment status is inactive or offboarded.' },
        { status: 403 }
      );
    }

    const { token, expiresAt } = issueStaffSessionCookieToken({
      userId: verified.uid,
      staffId: String(staff.staff_id),
    });

    const res = NextResponse.json({
      authenticated: true,
      employeeCode: staff.employee_code,
      staffRole: staff.staff_role,
      employeeCategory: staff.employee_category,
      designation: staff.designation,
      fullName: u.full_name || 'SKAVIA Staff',
    });

    res.cookies.set(STAFF_SESSION_COOKIE, token, {
      httpOnly: true,
      sameSite: 'lax',
      secure: process.env.NODE_ENV === 'production',
      path: '/',
      expires: expiresAt,
    });

    return res;
  } catch (err) {
    if (err instanceof z.ZodError) {
      return NextResponse.json({ error: 'Invalid credential payload.' }, { status: 400 });
    }
    return NextResponse.json({ error: 'Staff sign-in failed or token invalid.' }, { status: 401 });
  }
}
