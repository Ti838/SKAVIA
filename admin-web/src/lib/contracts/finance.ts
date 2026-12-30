import { z } from 'zod';

export const ApprovalRequestCreateSchema = z.object({
  actionType: z.enum([
    'PAYOUT_APPROVAL',
    'REFUND_APPROVAL',
    'COMMISSION_CHANGE',
    'SYSTEM_CONFIG',
  ]),
  entityId: z.string().min(1),
  reason: z.string().trim().min(8).max(500),
  idempotencyKey: z.string().min(12).max(120),
  amount: z.number().positive().optional(),
  feePercent: z.number().min(0).max(0.5).optional(),
  branchId: z.guid().nullable().optional(),
}).superRefine((input, ctx) => {
  if (input.actionType === 'COMMISSION_CHANGE' && input.feePercent === undefined) {
    ctx.addIssue({
      code: z.ZodIssueCode.custom,
      path: ['feePercent'],
      message: 'A commission percentage is required for a commission change.',
    });
  }
});

export const ApprovalDecisionSchema = z.object({
  approvalId: z.guid(),
  decision: z.enum(['Approved', 'Rejected']),
  checkerNotes: z.string().trim().min(5).max(500),
});

export const PayoutSettleSchema = z.object({
  gatewayPayoutRef: z.string().trim().min(4).max(120),
  notes: z.string().trim().max(500).optional(),
});

export const CASH_COMMISSION_METHODS = ['bKash', 'Nagad', 'Bank', 'Cash'] as const;

export const CashCommissionReceiptSchema = z.object({
  workerProfileId: z.guid(),
  amount: z.number().positive().max(10_000_000).multipleOf(0.01),
  method: z.enum(CASH_COMMISSION_METHODS),
  reference: z.string().trim().min(4).max(120),
});

export interface CashCommissionDue {
  worker_profile_id: string;
  worker_name: string;
  branch_id: string | null;
  outstanding: number;
}

export const RunReconciliationSchema = z.object({
  periodStart: z.string().datetime().optional(),
  periodEnd: z.string().datetime().optional(),
  branchId: z.guid().optional().nullable(),
});
