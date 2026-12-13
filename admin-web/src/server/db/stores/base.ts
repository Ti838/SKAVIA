import type { SupabaseClient } from '@supabase/supabase-js';
import type { AdminSessionRecord } from '../repository';

export interface SessionRowShape {
  session_id: string;
  user_id: string;
  app_scope: string | null;
  ip_address: string | null;
  device_info: string | null;
  permission_version_snapshot: number | null;
  step_up_expires_at: string | null;
  is_revoked?: boolean;
  revoked_at: string | null;
  revoked_by: string | null;
  created_at: string;
  expires_at: string;
}

export const SESSION_SELECT_COLUMNS =
  'session_id, user_id, app_scope, ip_address, device_info, permission_version_snapshot, step_up_expires_at, is_revoked, revoked_at, revoked_by, created_at, expires_at';

export function mapSessionRow(data: SessionRowShape): AdminSessionRecord {
  return {
    session_id: data.session_id,
    user_id: data.user_id,
    app_scope: data.app_scope ?? 'admin_web',
    ip_address: data.ip_address ?? null,
    device_label: data.device_info ?? null,
    permission_version_snapshot: data.permission_version_snapshot ?? 1,
    step_up_expires_at: data.step_up_expires_at ?? null,
    is_revoked: Boolean(data.is_revoked),
    revoked_at: data.revoked_at ?? null,
    revoked_by: data.revoked_by ?? null,
    created_at: data.created_at,
    expires_at: data.expires_at,
  };
}

export function firstJoined<T>(value: T | T[] | null | undefined): T | undefined {
  return Array.isArray(value) ? value[0] : value ?? undefined;
}

export type StoreDbClient = SupabaseClient;

export async function dispatchBestEffortUserEmail(
  db: StoreDbClient,
  userId: string | null | undefined,
  send: (recipient: { email: string; fullName: string }) => Promise<unknown>
): Promise<void> {
  if (!userId) return;
  try {
    const { data } = await db
      .from('users')
      .select('email, full_name')
      .eq('user_id', userId)
      .maybeSingle();
    if (!data?.email) return;
    await send({
      email: String(data.email),
      fullName: String(data.full_name || 'SKAVIA Member'),
    });
  } catch {
    // Email notification is best-effort after committed database changes.
  }
}
