import { describe, expect, it } from 'vitest';
import { readableStatus } from '../../src/components/ui/StatusBadge';

describe('status labels', () => {
  it.each([
    ['PendingApproval', 'Pending approval'],
    ['EscrowHeld', 'Escrow held'],
    ['active', 'Active'],
    ['In Progress', 'In Progress'],
    ['OPEN', 'OPEN'],
  ])('shows %s as %s', (stored, shown) => {
    expect(readableStatus(stored)).toBe(shown);
  });
});
