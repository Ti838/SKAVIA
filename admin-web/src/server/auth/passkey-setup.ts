import type { AdminSessionContext } from '@/lib/contracts';
import type { AdminRepository } from '../db/repository';
import { assertStepUp } from './rbac';

const FIRST_PASSKEY_WINDOW_MS = 10 * 60 * 1000;

/**
 * Adding a passkey needs a confirmed identity. An assigned admin who has none
 * yet has no way to confirm it, so right after signing in they may add their
 * first one. Any later passkey, and every passkey of the owner, needs step-up.
 */
export async function assertCanAddPasskey(
  session: AdminSessionContext,
  repo: AdminRepository,
  nowMs = Date.now()
): Promise<void> {
  if (!session.isPrimarySuperAdmin && !session.roles.includes('Super Admin')) {
    const [record, passkeys] = await Promise.all([
      repo.getAdminSession(session.sessionId),
      repo.listPasskeysForUser(session.userId),
    ]);
    const age = record ? nowMs - new Date(record.created_at).getTime() : Number.NaN;
    if (passkeys.length === 0 && age >= 0 && age <= FIRST_PASSKEY_WINDOW_MS) return;
  }
  assertStepUp(session);
}
