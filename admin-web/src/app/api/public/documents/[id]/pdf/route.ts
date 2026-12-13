import { createClient } from '@supabase/supabase-js';
import { verifyFirebaseIdToken } from '@/server/auth/firebase-jwt';
import { getServerEnvConfig } from '@/server/config/env';
import { FinancialEcosystemService } from '@/server/finance/financial-ecosystem-service';

export async function GET(req: Request, context: { params: Promise<{ id: string }> }) {
  const { id } = await context.params;
  const raw = req.headers.get('authorization') || '';
  const token = raw.toLowerCase().startsWith('bearer ') ? raw.slice(7).trim() : '';
  if (!token) return new Response(JSON.stringify({ error: 'Authentication required' }), { status: 401, headers: { 'Content-Type': 'application/json' } });

  try {
    const verified = await verifyFirebaseIdToken(token);
    const { supabaseUrl, supabaseServiceRoleKey } = getServerEnvConfig();
    const db = createClient(supabaseUrl, supabaseServiceRoleKey, { auth: { persistSession: false, autoRefreshToken: false } });
    const { data: userRow } = await db.from('users').select('user_id, status, account_status').eq('user_id', verified.uid).maybeSingle();
    if (!userRow || userRow.status !== 'Active' || (userRow.account_status && userRow.account_status !== 'active')) {
      return new Response(JSON.stringify({ error: 'Account inactive or suspended' }), { status: 403, headers: { 'Content-Type': 'application/json' } });
    }
    const url = new URL(req.url);
    const layout = url.searchParams.get('layout') === 'thermal80' ? 'thermal80' : 'a4';
    const svc = new FinancialEcosystemService(db);
    const rendered = await svc.renderDocumentPdfById({
      documentId: id,
      actorUserId: verified.uid,
      authorizedPartyUserId: verified.uid,
      layout,
    });
    return new Response(new Uint8Array(rendered.pdf), {
      status: 200,
      headers: {
        'Content-Type': 'application/pdf',
        'Content-Disposition': `attachment; filename="${rendered.documentNumber}.pdf"`,
        'Cache-Control': 'no-store',
      },
    });
  } catch (err) {
    const msg = err instanceof Error ? err.message : 'Unable to render financial document.';
    return new Response(JSON.stringify({ error: msg }), { status: msg.includes('Unauthorized') ? 403 : 404, headers: { 'Content-Type': 'application/json' } });
  }
}
