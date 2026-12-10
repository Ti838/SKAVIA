import { createClient } from '@supabase/supabase-js';
import { NextResponse } from 'next/server';
import { getServerEnvConfig } from '@/server/config/env';

export const dynamic = 'force-dynamic';

export async function GET() {
  try {
    const config = getServerEnvConfig();
    const supabase = createClient(config.supabaseUrl, config.supabaseServiceRoleKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    });
    const { error } = await supabase
      .from('branches')
      .select('branch_id', { head: true })
      .limit(1);

    if (error) throw error;

    return NextResponse.json(
      { status: 'ok', checks: { database: 'ok' } },
      { headers: { 'Cache-Control': 'no-store' } },
    );
  } catch {
    return NextResponse.json(
      { status: 'unavailable', checks: { database: 'unavailable' } },
      { status: 503, headers: { 'Cache-Control': 'no-store' } },
    );
  }
}
