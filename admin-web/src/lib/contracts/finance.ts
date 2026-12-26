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
  branchId: z.string().uuid().nullable().optional(),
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
  approvalId: z.string().uuid(),
  decision: z.enum(['Approved', 'Rejected']),
  checkerNotes: z.string().trim().min(5).max(500),
});

export const PayoutSettleSchema = z.object({
  gatewayPayoutRef: z.string().trim().min(4).max(120),
  notes: z.string().trim().max(500).optional(),
});

export const RunReconciliationSchema = z.object({
  periodStart: z.string().datetime().optional(),
  periodEnd: z.string().datetime().optional(),
  branchId: z.string().uuid().optional().nullable(),
});
