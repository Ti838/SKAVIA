import { NextResponse } from 'next/server';
import { createClient } from '@supabase/supabase-js';
import { verifyFirebaseIdToken } from '@/server/auth/firebase-jwt';
import { getServerEnvConfig } from '@/server/config/env';
import { FinancialEcosystemService } from '@/server/finance/financial-ecosystem-service';

export async function GET(req: Request) {
  const raw = req.headers.get('authorization') || '';
  const token = raw.toLowerCase().startsWith('bearer ') ? raw.slice(7).trim() : '';
  if (!token) return NextResponse.json({ error: 'Authentication required' }, { status: 401 });

  try {
    const verified = await verifyFirebaseIdToken(token);
    const { supabaseUrl, supabaseServiceRoleKey } = getServerEnvConfig();
    const db = createClient(supabaseUrl, supabaseServiceRoleKey, { auth: { persistSession: false, autoRefreshToken: false } });
    const { data: userRow } = await db.from('users').select('user_id, status, account_status').eq('user_id', verified.uid).maybeSingle();
    if (!userRow || userRow.status !== 'Active' || (userRow.account_status && userRow.account_status !== 'active')) {
      return NextResponse.json({ error: 'Account inactive or suspended' }, { status: 403 });
    }
    const url = new URL(req.url);
    const svc = new FinancialEcosystemService(db);
    const documents = await svc.listFinancialDocuments({
      branchFilter: null,
      ownerUserId: verified.uid,
      documentType: url.searchParams.get('documentType'),
      status: url.searchParams.get('status'),
    });
    return NextResponse.json({ documents });
  } catch {
    return NextResponse.json({ error: 'Unauthorized: invalid or expired session.' }, { status: 401 });
  }
}
