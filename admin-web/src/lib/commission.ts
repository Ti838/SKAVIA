/**
 * How an agreed price is shared. The customer pays the agreed price and nothing
 * on top. Each booking keeps the rate it was made with; these are the defaults.
 */
export const DEFAULT_PLATFORM_FEE = 0.15;
export const WORKER_POOL_SHARE = 1 - DEFAULT_PLATFORM_FEE;

/** What the specialists of a project share, in taka and paisa. */
export function workerPoolOf(totalBdt: number): number {
  return Math.round(Math.max(0, totalBdt) * WORKER_POOL_SHARE * 100) / 100;
}
