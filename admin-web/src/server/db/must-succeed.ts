/**
 * Supabase reports a failed write in its result instead of throwing, so an
 * unchecked write can fail while the page says it worked. Wrap any write whose
 * failure the admin has to know about.
 */
export async function mustSucceed<T extends { error: { message: string } | null }>(
  write: PromiseLike<T>,
  whatFailed: string
): Promise<T> {
  const result = await write;
  if (result.error) throw new Error(`${whatFailed}: ${result.error.message}`);
  return result;
}

/** `users.status` values the database accepts for each account state. */
export function userStatusFor(accountStatus: string): 'Active' | 'Suspended' | 'Inactive' {
  if (accountStatus === 'active') return 'Active';
  return accountStatus === 'deactivated' ? 'Inactive' : 'Suspended';
}
