import 'package:flutter/foundation.dart';

import '../../../../core/constants/database_tables.dart';
import '../../../../core/utils/supabase_guard.dart';

class OrganizationMemberRecord {
  final String memberId;
  final String userId;
  final String orgRole;
  final String status;
  final String fullName;
  final String? email;

  const OrganizationMemberRecord({
    required this.memberId,
    required this.userId,
    required this.orgRole,
    required this.status,
    required this.fullName,
    this.email,
  });

  factory OrganizationMemberRecord.fromMap(Map<String, dynamic> map) {
    final userObj = map['users'] as Map<String, dynamic>?;
    return OrganizationMemberRecord(
      memberId: map['member_id']?.toString() ?? '',
      userId: map['user_id']?.toString() ?? '',
      orgRole: map['org_role']?.toString() ?? 'Member',
      status: map['status']?.toString() ?? 'Active',
      fullName: (userObj?['full_name']?.toString().trim().isNotEmpty == true)
          ? userObj!['full_name'].toString().trim()
          : 'SKAVIA Member',
      email: userObj?['email']?.toString(),
    );
  }
}

class OrganizationInvitationRecord {
  final String invitationId;
  final String organizationId;
  final String? organizationName;
  final String inviteeEmail;
  final String orgRole;
  final String status;
  final DateTime? expiresAt;

  const OrganizationInvitationRecord({
    required this.invitationId,
    required this.organizationId,
    this.organizationName,
    required this.inviteeEmail,
    required this.orgRole,
    required this.status,
    this.expiresAt,
  });

  factory OrganizationInvitationRecord.fromMap(Map<String, dynamic> map) {
    return OrganizationInvitationRecord(
      invitationId: map['invitation_id']?.toString() ?? '',
      organizationId: map['organization_id']?.toString() ?? '',
      organizationName: map['organization_name']?.toString(),
      inviteeEmail: map['invitee_email']?.toString() ?? '',
      orgRole: map['org_role']?.toString() ?? 'Member',
      status: map['status']?.toString() ?? 'Pending',
      expiresAt: DateTime.tryParse(map['expires_at']?.toString() ?? ''),
    );
  }
}

class OrganizationFinancialSummary {
  final bool authorized;
  final int projectCount;
  final double totalBudget;
  final double paidTotal;
  final double skaviaFeeTotal;
  final double workerPoolTotal;

  const OrganizationFinancialSummary({
    this.authorized = false,
    this.projectCount = 0,
    this.totalBudget = 0,
    this.paidTotal = 0,
    this.skaviaFeeTotal = 0,
    this.workerPoolTotal = 0,
  });

  factory OrganizationFinancialSummary.fromMap(Map<String, dynamic> map) {
    return OrganizationFinancialSummary(
      authorized: map['authorized'] == true,
      projectCount: (map['project_count'] as num?)?.toInt() ?? 0,
      totalBudget: (map['total_budget'] as num?)?.toDouble() ?? 0,
      paidTotal: (map['paid_total'] as num?)?.toDouble() ?? 0,
      skaviaFeeTotal: (map['skavia_fee_total'] as num?)?.toDouble() ?? 0,
      workerPoolTotal: (map['worker_pool_total'] as num?)?.toDouble() ?? 0,
    );
  }
}

class OrganizationProfileRecord {
  final String organizationId;
  final String ownerUserId;
  final String name;
  final String? legalName;
  final String? tradeLicense;
  final String? taxBin;
  final String? headquartersAddress;
  final String verificationStatus;
  final bool isActive;
  final List<OrganizationMemberRecord> members;

  const OrganizationProfileRecord({
    required this.organizationId,
    required this.ownerUserId,
    required this.name,
    this.legalName,
    this.tradeLicense,
    this.taxBin,
    this.headquartersAddress,
    this.verificationStatus = 'Pending',
    this.isActive = true,
    this.members = const [],
  });
}

class OrganizationRemoteDataSource {
  /// Fetches the caller's Organization profile and visible members under RLS.
  Future<OrganizationProfileRecord?> fetchMyOrganization(String userId) async {
    final client = tryGetSupabaseClient();
    if (client == null || userId.isEmpty) return null;

    try {
      Map<String, dynamic>? orgRow = await client
          .from(DatabaseTables.organizationProfiles)
          .select(
            'organization_id, owner_user_id, name, legal_name, trade_license, tax_bin, headquarters_address, verification_status, is_active',
          )
          .eq('owner_user_id', userId)
          .eq('is_active', true)
          .maybeSingle();

      if (orgRow == null) {
        final memberRow = await client
            .from(DatabaseTables.organizationMembers)
            .select('organization_id')
            .eq('user_id', userId)
            .eq('status', 'Active')
            .limit(1)
            .maybeSingle();
        final orgId = memberRow?['organization_id']?.toString();
        if (orgId != null && orgId.isNotEmpty) {
          orgRow = await client
              .from(DatabaseTables.organizationProfiles)
              .select(
                'organization_id, owner_user_id, name, legal_name, trade_license, tax_bin, headquarters_address, verification_status, is_active',
              )
              .eq('organization_id', orgId)
              .eq('is_active', true)
              .maybeSingle();
        }
      }

      if (orgRow == null) return null;
      final orgId = orgRow['organization_id']?.toString() ?? '';
      if (orgId.isEmpty) return null;

      List<OrganizationMemberRecord> members = const [];
      try {
        final rpcRows = await client.rpc(
          'get_organization_members_for_app',
          params: {'p_organization_id': orgId},
        );
        if (rpcRows is List) {
          members = rpcRows.map((r) {
            final row = Map<String, dynamic>.from(r as Map);
            return OrganizationMemberRecord(
              memberId: row['member_id']?.toString() ?? '',
              userId: row['user_id']?.toString() ?? '',
              orgRole: row['org_role']?.toString() ?? 'Member',
              status: row['status']?.toString() ?? 'Active',
              fullName: (row['full_name']?.toString().trim().isNotEmpty == true)
                  ? row['full_name'].toString().trim()
                  : 'SKAVIA Member',
              email: row['email']?.toString(),
            );
          }).toList();
        }
      } catch (e) {
        debugPrint('[OrganizationRemoteDataSource] members read error: $e');
      }

      return OrganizationProfileRecord(
        organizationId: orgId,
        ownerUserId: orgRow['owner_user_id']?.toString() ?? '',
        name: orgRow['name']?.toString() ?? '',
        legalName: orgRow['legal_name']?.toString(),
        tradeLicense: orgRow['trade_license']?.toString(),
        taxBin: orgRow['tax_bin']?.toString(),
        headquartersAddress: orgRow['headquarters_address']?.toString(),
        verificationStatus:
            orgRow['verification_status']?.toString() ?? 'Pending',
        isActive: orgRow['is_active'] as bool? ?? true,
        members: members,
      );
    } catch (e) {
      debugPrint(
        '[OrganizationRemoteDataSource] fetchMyOrganization error: $e',
      );
      return null;
    }
  }

  /// The organization a new project belongs to, when the caller is allowed to
  /// create projects for it (Owner, Admin or Manager).
  Future<String?> fetchProjectOrganizationId(String userId) async {
    final org = await fetchMyOrganization(userId);
    if (org == null) return null;
    final canCreate =
        org.ownerUserId == userId ||
        org.members.any(
          (m) =>
              m.userId == userId &&
              m.status == 'Active' &&
              const ['Owner', 'Admin', 'Manager'].contains(m.orgRole),
        );
    return canCreate ? org.organizationId : null;
  }

  /// Creates or updates the Owner's organization profile under RLS.
  Future<bool> saveOrganizationProfile({
    required String userId,
    String? existingOrganizationId,
    required String name,
    String? legalName,
    String? tradeLicense,
    String? taxBin,
    String? headquartersAddress,
  }) async {
    final client = tryGetSupabaseClient();
    if (client == null || userId.isEmpty || name.trim().isEmpty) return false;

    try {
      String orgId = existingOrganizationId?.trim() ?? '';
      if (orgId.isEmpty) {
        final existing = await client
            .from(DatabaseTables.organizationProfiles)
            .select('organization_id')
            .eq('owner_user_id', userId)
            .limit(1)
            .maybeSingle();
        orgId = existing?['organization_id']?.toString() ?? '';
      }
      if (orgId.isEmpty) {
        final inserted = await client
            .from(DatabaseTables.organizationProfiles)
            .insert({
              'owner_user_id': userId,
              'name': name.trim(),
              if (legalName != null && legalName.trim().isNotEmpty)
                'legal_name': legalName.trim(),
              if (tradeLicense != null && tradeLicense.trim().isNotEmpty)
                'trade_license': tradeLicense.trim(),
              if (taxBin != null && taxBin.trim().isNotEmpty)
                'tax_bin': taxBin.trim(),
              if (headquartersAddress != null &&
                  headquartersAddress.trim().isNotEmpty)
                'headquarters_address': headquartersAddress.trim(),
            })
            .select('organization_id')
            .single();
        orgId = inserted['organization_id']?.toString() ?? '';
        if (orgId.isNotEmpty) {
          await client.from(DatabaseTables.organizationMembers).upsert({
            'organization_id': orgId,
            'user_id': userId,
            'org_role': 'Owner',
            'status': 'Active',
          }, onConflict: 'organization_id,user_id');
          await client
              .from(DatabaseTables.customerProfiles)
              .update({'organization_id': orgId, 'company_name': name.trim()})
              .eq('user_id', userId);
        }
      } else {
        await client
            .from(DatabaseTables.organizationProfiles)
            .update({
              'name': name.trim(),
              'legal_name': legalName?.trim(),
              'trade_license': tradeLicense?.trim(),
              'tax_bin': taxBin?.trim(),
              'headquarters_address': headquartersAddress?.trim(),
            })
            .eq('organization_id', orgId)
            .eq('owner_user_id', userId);
      }
      return true;
    } catch (e) {
      debugPrint(
        '[OrganizationRemoteDataSource] saveOrganizationProfile error: $e',
      );
      return false;
    }
  }

  /// Lists invitations for the organization (Owner / Active Admin).
  Future<List<OrganizationInvitationRecord>> fetchOrgInvitations(
    String organizationId,
  ) async {
    final client = tryGetSupabaseClient();
    if (client == null || organizationId.isEmpty) return const [];
    try {
      final rows = await client
          .from('organization_invitations')
          .select(
            'invitation_id, organization_id, invitee_email, org_role, status, expires_at',
          )
          .eq('organization_id', organizationId)
          .order('created_at', ascending: false);
      return (rows as List)
          .map(
            (r) => OrganizationInvitationRecord.fromMap(
              Map<String, dynamic>.from(r),
            ),
          )
          .toList();
    } catch (e) {
      debugPrint(
        '[OrganizationRemoteDataSource] fetchOrgInvitations error: $e',
      );
      return const [];
    }
  }

  /// Lists pending incoming invitations for the current authenticated user.
  Future<List<OrganizationInvitationRecord>> fetchMyPendingInvitations() async {
    final client = tryGetSupabaseClient();
    if (client == null) return const [];
    try {
      final rows = await client.rpc('get_my_pending_organization_invitations');
      if (rows is List) {
        return rows
            .map(
              (r) => OrganizationInvitationRecord.fromMap(
                Map<String, dynamic>.from(r),
              ),
            )
            .toList();
      }
      return const [];
    } catch (e) {
      debugPrint(
        '[OrganizationRemoteDataSource] fetchMyPendingInvitations error: $e',
      );
      return const [];
    }
  }

  Future<Map<String, dynamic>> inviteMember({
    required String organizationId,
    required String email,
    required String orgRole,
  }) async {
    final client = tryGetSupabaseClient();
    if (client == null) {
      return {'success': false, 'error': 'Offline: cannot send invitation.'};
    }
    try {
      final res = await client.rpc(
        'invite_organization_member',
        params: {
          'p_organization_id': organizationId,
          'p_invitee_email': email.trim(),
          'p_org_role': orgRole,
        },
      );
      return res is Map
          ? Map<String, dynamic>.from(res)
          : {'success': false, 'error': 'Unexpected server response.'};
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  Future<Map<String, dynamic>> respondToInvitation({
    required String invitationId,
    required String action,
    String? token,
  }) async {
    final client = tryGetSupabaseClient();
    if (client == null) {
      return {'success': false, 'error': 'Offline: cannot respond.'};
    }
    try {
      final res = await client.rpc(
        'respond_organization_invitation',
        params: {
          'p_invitation_id': invitationId,
          'p_action': action,
          if (token != null && token.isNotEmpty) 'p_token': token,
        },
      );
      return res is Map
          ? Map<String, dynamic>.from(res)
          : {'success': false, 'error': 'Unexpected server response.'};
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  Future<Map<String, dynamic>> manageInvitation({
    required String invitationId,
    required String action,
  }) async {
    final client = tryGetSupabaseClient();
    if (client == null) {
      return {'success': false, 'error': 'Offline: cannot update invitation.'};
    }
    try {
      final res = await client.rpc(
        'manage_organization_invitation',
        params: {'p_invitation_id': invitationId, 'p_action': action},
      );
      return res is Map
          ? Map<String, dynamic>.from(res)
          : {'success': false, 'error': 'Unexpected server response.'};
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  Future<Map<String, dynamic>> changeMemberRole({
    required String organizationId,
    required String memberId,
    required String newRole,
  }) async {
    final client = tryGetSupabaseClient();
    if (client == null) {
      return {'success': false, 'error': 'Offline: cannot update role.'};
    }
    try {
      final res = await client.rpc(
        'change_organization_member_role',
        params: {
          'p_organization_id': organizationId,
          'p_member_id': memberId,
          'p_new_role': newRole,
        },
      );
      return res is Map
          ? Map<String, dynamic>.from(res)
          : {'success': false, 'error': 'Unexpected server response.'};
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  Future<Map<String, dynamic>> removeMember({
    required String organizationId,
    required String memberId,
  }) async {
    final client = tryGetSupabaseClient();
    if (client == null) {
      return {'success': false, 'error': 'Offline: cannot remove member.'};
    }
    try {
      final res = await client.rpc(
        'remove_organization_member',
        params: {'p_organization_id': organizationId, 'p_member_id': memberId},
      );
      return res is Map
          ? Map<String, dynamic>.from(res)
          : {'success': false, 'error': 'Unexpected server response.'};
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  Future<Map<String, dynamic>> transferOwnership({
    required String organizationId,
    required String newOwnerUserId,
  }) async {
    final client = tryGetSupabaseClient();
    if (client == null) {
      return {'success': false, 'error': 'Offline: cannot transfer ownership.'};
    }
    try {
      final res = await client.rpc(
        'transfer_organization_ownership',
        params: {
          'p_organization_id': organizationId,
          'p_new_owner_user_id': newOwnerUserId,
        },
      );
      return res is Map
          ? Map<String, dynamic>.from(res)
          : {'success': false, 'error': 'Unexpected server response.'};
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  Future<OrganizationFinancialSummary> fetchFinancialSummary(
    String organizationId,
  ) async {
    final client = tryGetSupabaseClient();
    if (client == null || organizationId.isEmpty) {
      return const OrganizationFinancialSummary();
    }
    try {
      final res = await client.rpc(
        'get_organization_financial_summary',
        params: {'p_organization_id': organizationId},
      );
      if (res is Map) {
        return OrganizationFinancialSummary.fromMap(
          Map<String, dynamic>.from(res),
        );
      }
      return const OrganizationFinancialSummary();
    } catch (e) {
      debugPrint(
        '[OrganizationRemoteDataSource] fetchFinancialSummary error: $e',
      );
      return const OrganizationFinancialSummary();
    }
  }
}
