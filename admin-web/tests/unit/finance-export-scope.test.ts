import { createClient } from '@supabase/supabase-js';
import { describe, expect, it } from 'vitest';
import {
  listCreditNotesForExport,
  listReceiptsForExport,
} from '@/server/finance/export-store';

describe('finance document export branch scope', () => {
  it('filters receipts and credit notes through their payment branch', async () => {
    const requests: URL[] = [];
    const db = createClient('https://unit-test.supabase.co', 'test-service-role-key', {
      global: {
        fetch: async (input) => {
          requests.push(new URL(input instanceof Request ? input.url : String(input)));
          return new Response('[]', {
            status: 200,
            headers: {
              'Content-Type': 'application/json',
              'Content-Range': '*/0',
            },
          });
        },
      },
    });

    await listReceiptsForExport(db, ['tech-branch']);
    await listCreditNotesForExport(db, ['tech-branch']);

    expect(requests.map((request) => request.pathname)).toEqual([
      '/rest/v1/payment_receipts',
      '/rest/v1/credit_notes',
    ]);
    expect(
      requests.map((request) => request.searchParams.get('payment.branch_id'))
    ).toEqual(['in.(tech-branch)', 'in.(tech-branch)']);
  });

  it('fails closed for an empty branch assignment', async () => {
    const db = createClient('https://unit-test.supabase.co', 'test-service-role-key');

    await expect(listReceiptsForExport(db, [])).resolves.toEqual([]);
    await expect(listCreditNotesForExport(db, [])).resolves.toEqual([]);
  });
});
