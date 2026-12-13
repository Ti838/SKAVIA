import { createHash } from 'node:crypto';
import { NextResponse } from 'next/server';
import { createClient } from '@supabase/supabase-js';
import { z } from 'zod';
import { verifyFirebaseIdToken } from '@/server/auth/firebase-jwt';
import { getServerEnvConfig } from '@/server/config/env';

const BootstrapInputSchema = z.object({
  idToken: z.string().min(20),
  setupToken: z.string().min(16).max(200),
  fullName: z.string().trim().min(2).max(150),
});

export async function GET() {
  const cfg = getServerEnvConfig();
  if (!cfg.supabaseUrl || !cfg.supabaseServiceRoleKey) {
    return NextResponse.json({ completed: false, unconfigured: true }, { status: 503 });
  }
  const db = createClient(cfg.supabaseUrl, cfg.supabaseServiceRoleKey, { auth: { persistSession: false, autoRefreshToken: false } });
  const { data } = await db
    .from('system_bootstrap_state')
    .select('is_completed, completed_at')
    .eq('bootstrap_key', 'primary_super_admin')
    .maybeSingle();

  return NextResponse.json({
    completed: Boolean(data?.is_completed),
    completedAt: data?.is_completed ? data.completed_at : null,
  }, { headers: { 'Cache-Control': 'no-store' } });
}

export async function POST(req: Request) {
  const cfg = getServerEnvConfig();
  if (!cfg.supabaseUrl || !cfg.supabaseServiceRoleKey) {
    return NextResponse.json({ error: 'Bootstrap service unconfigured.' }, { status: 503 });
  }
  try {
    const input = BootstrapInputSchema.parse(await req.json());
    const verified = await verifyFirebaseIdToken(input.idToken);
    if (!verified.email) {
      return NextResponse.json({ error: 'Verified email required for owner Super Admin bootstrap.' }, { status: 400 });
    }
    const tokenHash = createHash('sha256').update(input.setupToken.trim()).digest('hex');
    const db = createClient(cfg.supabaseUrl, cfg.supabaseServiceRoleKey, { auth: { persistSession: false, autoRefreshToken: false } });
    const { data, error } = await db.rpc('bootstrap_primary_super_admin_atomic', {
      p_setup_token_hash: tokenHash,
      p_user_id: verified.uid,
      p_email: verified.email,
      p_full_name: input.fullName,
    });
    if (error) {
      return NextResponse.json({ error: error.message }, { status: 500 });
    }
    const result = (data || {}) as { success?: boolean; error_code?: string; message?: string };
    if (!result.success) {
      return NextResponse.json(result, { status: result.error_code === 'INVALID_BOOTSTRAP_TOKEN' ? 403 : 409 });
    }
    return NextResponse.json(result, { status: 201 });
  } catch (err) {
    return NextResponse.json(
      { error: err instanceof Error ? err.message : 'Bootstrap request failed.' },
      { status: 400 }
    );
  }
}
