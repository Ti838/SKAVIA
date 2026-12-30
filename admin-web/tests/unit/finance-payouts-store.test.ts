import { describe, expect, it, vi } from 'vitest';
import type { StoreDbClient } from '../../src/server/db/stores/base';
import { FinancePayoutsStore } from '../../src/server/db/stores/finance-payouts-store';

const input = { payoutId: 'payout-1', actorUserId: 'admin-1', gatewayPayoutRef: 'BKASH-1' };

describe('payout settlement', () => {
  it('writes balances only through the atomic database function', async () => {
    const rpc = vi.fn().mockResolvedValue({ data: null, error: { message: 'Nothing was changed.' } });
    const from = vi.fn();
    const store = new FinancePayoutsStore({ rpc, from } as unknown as StoreDbClient);

    await expect(store.settlePayoutRequest(input)).rejects.toThrow('Nothing was changed.');
    expect(rpc).toHaveBeenCalledWith('settle_payout_request', {
      p_payout_id: 'payout-1',
      p_actor_user_id: 'admin-1',
      p_gateway_payout_ref: 'BKASH-1',
    });
    expect(from).not.toHaveBeenCalled();
  });
});
