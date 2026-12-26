export const STAFF_PERMISSION_KEYS = [
  'staff.self',
  'hr.directory.view',
  'hr.recruitment.manage',
  'hr.leave.manage',
  'hr.staff.manage',
] as const;

export type StaffPermissionKey = (typeof STAFF_PERMISSION_KEYS)[number];

export const PERMISSION_KEYS = [
  'analytics.global.view',
  'branch.analytics.view',
  'branch.view',
  'branch.manage',
  'branch.staff.assign',
  'customer.view',
  'customer.update',
  'customer.suspend',
  'worker.view',
  'worker.verify',
  'worker.suspend',
  'worker.branch.assign',
  'worker.availability.view',
  'service.view',
  'service.manage',
  'service.branch.manage',
  'pricing.manage',
  'commission.manage',
  'booking.view',
  'booking.manage',
  'project.team.manage',
  'complaint.view',
  'complaint.manage',
  'dispute.view',
  'dispute.resolve',
  'payment.view',
  'payment.refund.request',
  'payment.refund.approve',
  'payout.view',
  'payout.request',
  'payout.approve',
  'report.view',
  'admin.view',
  'admin.invite',
  'admin.create',
  'admin.suspend',
  'admin.permission.update',
  'security.audit.view',
  'security.incident.manage',
  'security.session.revoke',
  'system.settings.manage',
  'system.backup.view',
  'release.view',
  'release.manage',
  'release.publish',
  'hr.view',
  'hr.manage',
  'staff.self',
] as const;

export type PermissionKey = (typeof PERMISSION_KEYS)[number];

export const STEP_UP_REQUIRED_PERMISSIONS: ReadonlySet<PermissionKey> = new Set([
  'branch.manage',
  'branch.staff.assign',
  'customer.suspend',
  'worker.suspend',
  'pricing.manage',
  'commission.manage',
  'dispute.resolve',
  'payment.refund.request',
  'payment.refund.approve',
  'payout.request',
  'payout.approve',
  'admin.invite',
  'admin.create',
  'admin.suspend',
  'admin.permission.update',
  'security.audit.view',
  'security.incident.manage',
  'security.session.revoke',
  'system.settings.manage',
  'release.manage',
  'release.publish',
]);

export interface PermissionOverrideRecord {
  permission_key: PermissionKey;
  effect: 'ALLOW' | 'DENY';
  expires_at: string | null;
}
