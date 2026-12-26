import { describe, expect, it } from 'vitest';
import { DEFAULT_PLATFORM_FEE, WORKER_POOL_SHARE, workerPoolOf } from '@/lib/commission';

describe('how an agreed price is shared', () => {
  it('is 15% for SKAVIA, 85% for the specialists and nothing on top', () => {
    expect(DEFAULT_PLATFORM_FEE).toBe(0.15);
    expect(WORKER_POOL_SHARE).toBe(0.85);
    expect(DEFAULT_PLATFORM_FEE + WORKER_POOL_SHARE).toBe(1);
  });

  it('rounds the pool to the paisa', () => {
    expect(workerPoolOf(1000)).toBe(850);
    expect(workerPoolOf(33.33)).toBe(28.33);
    expect(workerPoolOf(-5)).toBe(0);
  });
});
