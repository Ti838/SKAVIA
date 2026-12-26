import { z } from 'zod';

export const BranchCreateSchema = z.object({
  name: z.string().trim().min(3).max(100),
  code: z.string().trim().toUpperCase().regex(/^[A-Z0-9_-]{2,20}$/),
  description: z.string().trim().max(500).optional(),
  managerId: z.string().trim().min(1).nullable().optional(),
});

export const BranchUpdateSchema = z.object({
  name: z.string().trim().min(3).max(100).optional(),
  description: z.string().trim().max(500).nullable().optional(),
  isActive: z.boolean().optional(),
  managerId: z.string().trim().min(1).nullable().optional(),
});

export const CustomerUpdateSchema = z.object({
  fullName: z.string().trim().min(2).max(150).optional(),
  location: z.string().trim().min(2).max(150).optional(),
  accountStatus: z.enum(['active', 'suspended', 'deactivated']).optional(),
  reason: z.string().trim().min(5).max(500).optional(),
});

export const WorkerActionSchema = z.object({
  action: z.enum(['suspend', 'reactivate', 'assign_branch']),
  branchId: z.string().uuid().optional(),
  reason: z.string().trim().min(5).max(500),
});

export const VerificationDecisionSchema = z.object({
  decision: z.enum(['Approved', 'Rejected']),
  reviewNotes: z.string().trim().min(5).max(1000),
  checklist: z
    .object({
      nidMatched: z.boolean(),
      documentLegible: z.boolean(),
      policeClearanceChecked: z.boolean().optional(),
    })
    .optional(),
});

export const BookingActionSchema = z.object({
  action: z.enum(['assign_worker', 'reschedule', 'cancel', 'complete']),
  workerProfileId: z.string().uuid().optional(),
  scheduledAt: z.string().datetime().optional(),
  reason: z.string().trim().min(5).max(500),
});

export const AdminTaskStatusUpdateSchema = z.object({
  taskId: z.string().uuid(),
  status: z.enum(['Assigned', 'In Progress', 'Submitted', 'Verified', 'Rejected']),
  revisionNotes: z.string().trim().max(500).optional(),
});

export const NotificationBroadcastSchema = z.object({
  targetMode: z.enum(['all', 'role', 'user']).default('all'),
  targetRole: z.enum(['Customer', 'Worker', 'Business Client']).optional(),
  targetUserId: z.string().trim().min(1).optional(),
  title: z.string().trim().min(3).max(150),
  body: z.string().trim().min(5).max(1000),
  category: z.enum(['system', 'booking', 'security', 'app_update']).default('system'),
  actionRoute: z.string().trim().max(120).optional(),
});

export const DisputeResolveSchema = z.object({
  resolution: z.string().trim().min(10).max(1500),
  status: z.enum(['Resolved', 'Dismissed']),
  noteType: z.enum(['Internal', 'Decision', 'RefundRecommendation']).default('Decision'),
  recommendedRefundAmount: z.number().nonnegative().optional(),
});

export const ServiceManageSchema = z.object({
  type: z.enum(['category', 'service', 'skill']),
  action: z.enum(['create', 'update', 'toggle']),
  id: z.string().uuid().optional(),
  branchId: z.string().uuid().optional(),
  categoryId: z.string().uuid().optional(),
  name: z.string().trim().min(2).max(150).optional(),
  slug: z.string().trim().min(2).max(100).optional(),
  iconName: z.string().trim().min(1).max(50).optional(),
  description: z.string().max(2000).optional(),
  basePrice: z.number().nonnegative().optional(),
  isPublished: z.boolean().optional(),
  isPricePublic: z.boolean().optional(),
  publicationConfirmed: z.boolean().optional(),
  isActive: z.boolean().optional(),
});

export const IncidentCreateSchema = z.object({
  title: z.string().trim().min(5).max(200),
  severity: z.enum(['Low', 'Medium', 'High', 'Critical']),
  summary: z.string().trim().min(10).max(2000),
  affectedUserId: z.string().optional(),
  branchId: z.string().uuid().optional(),
});

export const IncidentUpdateSchema = z.object({
  incidentId: z.string().uuid(),
  status: z.enum(['Investigating', 'Contained', 'Resolved', 'Closed']),
  containmentNote: z.string().trim().min(5).max(1000).optional(),
});
