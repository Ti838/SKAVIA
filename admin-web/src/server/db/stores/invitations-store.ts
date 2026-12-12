import type {
  InvitableAdminRole,
  InvitationDeliveryStatus,
  InvitationStatus,
  AdminWorkspaceKey,
  PermissionKey,
} from '@/lib/contracts';
import type { AdminInvitationRecord } from '../repository';
import type { StoreDbClient } from './base';

const INVITATION_SELECT_COLUMNS =
  'invitation_id, full_name, email, role_name, assigned_branch_ids, assigned_workspace_keys, default_workspace_key, permission_profile, note, token_hash, status, delivery_status, delivery_error, require_approval, invited_by, approved_by, activated_user_id, expires_at, sent_at, opened_at, setup_started_at, approved_at, activated_at, revoked_at, archived_at, archived_by, created_at';

export class SupabaseInvitationsStore {
  constructor(private readonly db: StoreDbClient) {}

  private async hydrateInvitations(
    rows: Array<Record<string, unknown>>
  ): Promise<AdminInvitationRecord[]> {
    if (rows.length === 0) return [];
    const { data: branches } = await this.db.from('branches').select('branch_id, name');
    const branchMap = new Map<string, string>();
    for (const b of branches ?? []) branchMap.set(b.branch_id, b.name);

    return rows.map((r) => {
      const branchIds = Array.isArray(r.assigned_branch_ids)
        ? (r.assigned_branch_ids as string[])
        : [];
      const rawStatus = String(r.status || 'Draft') as InvitationStatus;
      const isExpired =
        rawStatus !== 'Active' &&
        rawStatus !== 'PendingApproval' &&
        rawStatus !== 'Revoked' &&
        rawStatus !== 'Suspended' &&
        new Date(String(r.expires_at)).getTime() <= Date.now();
      return {
        invitation_id: String(r.invitation_id),
        full_name: String(r.full_name),
        email: String(r.email),
        role_name: String(r.role_name) as InvitableAdminRole,
        assigned_branch_ids: branchIds,
        assigned_workspace_keys: Array.isArray(r.assigned_workspace_keys)
          ? r.assigned_workspace_keys as AdminWorkspaceKey[]
          : [],
        default_workspace_key: String(r.default_workspace_key || 'dashboard') as AdminWorkspaceKey,
        assigned_branch_names: branchIds.map((id) => branchMap.get(id) || id),
        permission_profile: Array.isArray(r.permission_profile)
          ? (r.permission_profile as Array<{ permissionKey: PermissionKey; effect: 'ALLOW' | 'DENY' }>)
          : [],
        note: (r.note as string | null) ?? null,
        token_hash: String(r.token_hash),
        status: isExpired ? 'Expired' : rawStatus,
        delivery_status: String(r.delivery_status || 'Pending') as InvitationDeliveryStatus,
        delivery_error: (r.delivery_error as string | null) ?? null,
        require_approval: Boolean(r.require_approval),
        invited_by: String(r.invited_by),
        approved_by: (r.approved_by as string | null) ?? null,
        activated_user_id: (r.activated_user_id as string | null) ?? null,
        expires_at: String(r.expires_at),
        sent_at: (r.sent_at as string | null) ?? null,
        opened_at: (r.opened_at as string | null) ?? null,
        setup_started_at: (r.setup_started_at as string | null) ?? null,
        approved_at: (r.approved_at as string | null) ?? null,
        activated_at: (r.activated_at as string | null) ?? null,
        revoked_at: (r.revoked_at as string | null) ?? null,
        archived_at: (r.archived_at as string | null) ?? null,
        archived_by: (r.archived_by as string | null) ?? null,
        created_at: String(r.created_at),
      };
    });
  }

  async createAdminInvitation(input: {
    fullName: string;
    email: string;
    roleName: InvitableAdminRole;
    branchIds: string[];
    workspaceKeys: AdminWorkspaceKey[];
    defaultWorkspace: AdminWorkspaceKey;
    permissionProfile: Array<{ permissionKey: PermissionKey; effect: 'ALLOW' | 'DENY' }>;
    note?: string;
    tokenHash: string;
    requireApproval: boolean;
    expiresAt: string;
    invitedBy: string;
  }): Promise<AdminInvitationRecord> {
    const normalizedEmail = input.email.trim().toLowerCase();
    const { data: existingInvites } = await this.db
      .from('admin_invitations')
      .select('invitation_id, status, expires_at')
      .eq('email', normalizedEmail)
      .in('status', ['Draft', 'Invited', 'Delivered', 'Opened', 'SetupInProgress', 'PendingApproval', 'Failed']);
    const hasOpenInvite = (existingInvites ?? []).some(
      (row) => row.status === 'PendingApproval' || new Date(String(row.expires_at)).getTime() > Date.now()
    );
    if (hasOpenInvite) {
      throw new Error('An active or pending invitation already exists for this email address.');
    }

    if (input.branchIds.length > 0) {
      const { data: validBranches, error: branchErr } = await this.db
        .from('branches')
        .select('branch_id')
        .in('branch_id', input.branchIds)
        .eq('is_active', true);
      if (branchErr || (validBranches ?? []).length !== input.branchIds.length) {
        throw new Error('One or more assigned branches do not exist or are inactive.');
      }
    }

    const { data, error } = await this.db
      .from('admin_invitations')
      .insert({
        full_name: input.fullName,
        email: normalizedEmail,
        role_name: input.roleName,
        assigned_branch_ids: input.branchIds,
        assigned_workspace_keys: input.workspaceKeys,
        default_workspace_key: input.defaultWorkspace,
        permission_profile: input.permissionProfile,
        note: input.note ?? null,
        token_hash: input.tokenHash,
        status: 'Invited',
        delivery_status: 'Pending',
        require_approval: input.requireApproval,
        invited_by: input.invitedBy,
        expires_at: input.expiresAt,
      })
      .select(INVITATION_SELECT_COLUMNS)
      .single();

    if (error || !data) {
      throw new Error(`Failed creating invitation: ${error?.message ?? 'unknown'}`);
    }
    const hydrated = await this.hydrateInvitations([data as Record<string, unknown>]);
    const record = hydrated[0];
    if (!record) throw new Error('Failed hydrating created invitation');
    return record;
  }

  async listAdminInvitations(
    invitedBy?: string,
    archivedOnly = false
  ): Promise<AdminInvitationRecord[]> {
    let query = this.db
      .from('admin_invitations')
      .select(INVITATION_SELECT_COLUMNS)
      .order('created_at', { ascending: false })
      .limit(200);
    if (invitedBy) query = query.eq('invited_by', invitedBy);
    query = archivedOnly ? query.not('archived_at', 'is', null) : query.is('archived_at', null);
    const { data, error } = await query;
    if (error) throw new Error(`Failed reading invitations: ${error.message}`);
    return this.hydrateInvitations((data ?? []) as Array<Record<string, unknown>>);
  }

  async archiveAdminInvitation(input: {
    invitationId: string;
    actorUserId: string;
    archived: boolean;
    expectedStatus: InvitationStatus;
  }): Promise<AdminInvitationRecord | null> {
    const { data: current, error: readError } = await this.db
      .from('admin_invitations')
      .select('status, expires_at, activated_user_id, archived_at')
      .eq('invitation_id', input.invitationId)
      .maybeSingle();
    if (readError) throw new Error(`Failed validating invitation archive: ${readError.message}`);
    if (!current) return null;

    const rawStatus = String(current.status || 'Draft') as InvitationStatus;
    const isExpired =
      rawStatus !== 'Active' &&
      rawStatus !== 'PendingApproval' &&
      rawStatus !== 'Revoked' &&
      rawStatus !== 'Suspended' &&
      new Date(String(current.expires_at)).getTime() <= Date.now();
    const currentStatus = isExpired ? 'Expired' : rawStatus;
    if (currentStatus !== input.expectedStatus) return null;

    if (input.archived) {
      const safelyInactive =
        currentStatus === 'Revoked' ||
        currentStatus === 'Expired' ||
        currentStatus === 'Suspended' ||
        (currentStatus === 'Active' && Boolean(current.activated_user_id));
      if (!safelyInactive || current.archived_at) return null;
    } else if (!current.archived_at) {
      return null;
    }

    let update = this.db
      .from('admin_invitations')
      .update({
        archived_at: input.archived ? new Date().toISOString() : null,
        archived_by: input.archived ? input.actorUserId : null,
        updated_at: new Date().toISOString(),
      })
      .eq('invitation_id', input.invitationId)
      .eq('status', rawStatus)
      .eq('expires_at', current.expires_at);
    update = input.archived
      ? update.is('archived_at', null)
      : update.not('archived_at', 'is', null);
    const { data, error } = await update.select(INVITATION_SELECT_COLUMNS).maybeSingle();
    if (error) throw new Error(`Failed updating invitation archive: ${error.message}`);
    if (!data) return null;
    const hydrated = await this.hydrateInvitations([data as Record<string, unknown>]);
    return hydrated[0] ?? null;
  }

  async getInvitationById(invitationId: string): Promise<AdminInvitationRecord | null> {
    const { data, error } = await this.db
      .from('admin_invitations')
      .select(INVITATION_SELECT_COLUMNS)
      .eq('invitation_id', invitationId)
      .maybeSingle();
    if (error) throw new Error(`Failed reading invitation: ${error.message}`);
    if (!data) return null;
    const hydrated = await this.hydrateInvitations([data as Record<string, unknown>]);
    return hydrated[0] ?? null;
  }

  async getInvitationByTokenHash(tokenHash: string): Promise<AdminInvitationRecord | null> {
    const { data, error } = await this.db
      .from('admin_invitations')
      .select(INVITATION_SELECT_COLUMNS)
      .eq('token_hash', tokenHash)
      .maybeSingle();
    if (error) throw new Error(`Failed reading invitation by token: ${error.message}`);
    if (!data) return null;
    const hydrated = await this.hydrateInvitations([data as Record<string, unknown>]);
    return hydrated[0] ?? null;
  }

  async updateInvitationState(
    invitationId: string,
    patch: Partial<{
      token_hash: string;
      status: InvitationStatus;
      delivery_status: InvitationDeliveryStatus;
      delivery_error: string | null;
      approved_by: string | null;
      activated_user_id: string | null;
      expires_at: string;
      sent_at: string | null;
      opened_at: string | null;
      setup_started_at: string | null;
      approved_at: string | null;
      activated_at: string | null;
      revoked_at: string | null;
    }>
  ): Promise<AdminInvitationRecord> {
    const { data, error } = await this.db
      .from('admin_invitations')
      .update({ ...patch, updated_at: new Date().toISOString() })
      .eq('invitation_id', invitationId)
      .select(INVITATION_SELECT_COLUMNS)
      .single();
    if (error || !data) {
      throw new Error(`Failed updating invitation: ${error?.message ?? 'unknown'}`);
    }
    const hydrated = await this.hydrateInvitations([data as Record<string, unknown>]);
    const record = hydrated[0];
    if (!record) throw new Error('Failed hydrating updated invitation');
    return record;
  }

  async claimInvitationForSetup(invitationId: string): Promise<boolean> {
    const now = new Date().toISOString();
    const { data, error } = await this.db
      .from('admin_invitations')
      .update({
        status: 'SetupInProgress',
        setup_started_at: now,
        updated_at: now,
      })
      .eq('invitation_id', invitationId)
      .in('status', ['Draft', 'Invited', 'Delivered', 'Opened', 'Failed'])
      .gt('expires_at', now)
      .select('invitation_id')
      .maybeSingle();
    if (error) {
      throw new Error(`Failed claiming invitation for setup: ${error.message}`);
    }
    return Boolean(data);
  }

  async activateInvitedAdmin(input: {
    invitationId: string;
    userId: string;
    email: string;
    fullName: string;
    status: 'PendingApproval' | 'Active';
  }): Promise<void> {
    const { error: rpcError } = await this.db.rpc('activate_admin_invitation_atomic', {
      p_invitation_id: input.invitationId,
      p_user_id: input.userId,
      p_email: input.email,
      p_full_name: input.fullName,
    });
    if (!rpcError) return;
    throw new Error(`Atomic invitation activation failed: ${rpcError.message}`);
  }
}

