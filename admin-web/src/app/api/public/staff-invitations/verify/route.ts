import { createClient } from '@supabase/supabase-js';
import { NextResponse } from 'next/server';
import { hashToken } from '@/server/auth/crypto-tokens';
import { getServerEnvConfig } from '@/server/config/env';

function maskEmail(email: string): string {
  const [local = '', domain = ''] = email.split('@');
  if (!domain) return '***';
  return `${local.slice(0, Math.min(2, local.length))}***@${domain}`;
}

export async function GET(req: Request) {
  const url = new URL(req.url);
  const rawToken = (url.searchParams.get('token') || '').trim();
  if (rawToken.length < 24) {
    return NextResponse.json({ error: 'Staff invitation token missing or invalid.' }, { status: 400 });
  }

  const cfg = getServerEnvConfig();
  const db = createClient(cfg.supabaseUrl, cfg.supabaseServiceRoleKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });

  const tokenHash = hashToken(rawToken);
  const { data: inv, error } = await db
    .from('staff_invitations')
    .select(
      'invitation_id, full_name, email, designation, staff_role, employment_type, status, expires_at, opened_at, departments(name)'
    )
    .eq('token_hash', tokenHash)
    .maybeSingle();

  if (error || !inv) {
    return NextResponse.json({ error: 'Staff invitation link is invalid or superseded.' }, { status: 404 });
  }
  if (inv.status === 'Revoked') {
    return NextResponse.json({ error: 'This staff onboarding link was revoked by HR.' }, { status: 410 });
  }
  if (inv.status === 'Activated') {
    return NextResponse.json({ error: 'This staff invitation was already activated.' }, { status: 409 });
  }
  if (inv.status === 'Expired' || new Date(String(inv.expires_at)).getTime() <= Date.now()) {
    return NextResponse.json({ error: 'This staff onboarding invitation has expired.' }, { status: 410 });
  }

  if (inv.status === 'Invited' || inv.status === 'Delivered' || inv.status === 'Draft') {
    await db
      .from('staff_invitations')
      .update({
        status: 'Opened',
        opened_at: inv.opened_at ?? new Date().toISOString(),
      })
      .eq('invitation_id', inv.invitation_id);
  }

  const deptRel = inv.departments as { name?: string } | Array<{ name?: string }> | null;
  const deptName = (Array.isArray(deptRel) ? deptRel[0]?.name : deptRel?.name) ?? 'SKAVIA Corporate';

  return NextResponse.json({
    invitation: {
      invitation_id: inv.invitation_id,
      full_name: inv.full_name,
      email: inv.email,
      maskedEmail: maskEmail(String(inv.email)),
      designation: inv.designation,
      staff_role: inv.staff_role,
      employment_type: inv.employment_type,
      department_name: deptName,
      expires_at: inv.expires_at,
    },
  });
}
