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
              .maybeSingle();
        }
      }

      if (orgRow == null) return null;
      final orgId = orgRow['organization_id']?.toString() ?? '';
      if (orgId.isEmpty) return null;

      List<OrganizationMemberRecord> members = const [];
      try {
        final memRows = await client
            .from(DatabaseTables.organizationMembers)
            .select('member_id, user_id, org_role, status, users(full_name, email)')
            .eq('organization_id', orgId)
            .order('joined_at', ascending: true);
        members = (memRows as List)
            .map((r) => OrganizationMemberRecord.fromMap(Map<String, dynamic>.from(r)))
            .toList();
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
        verificationStatus: orgRow['verification_status']?.toString() ?? 'Pending',
        isActive: orgRow['is_active'] as bool? ?? true,
        members: members,
      );
    } catch (e) {
      debugPrint('[OrganizationRemoteDataSource] fetchMyOrganization error: $e');
      return null;
    }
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
      debugPrint('[OrganizationRemoteDataSource] saveOrganizationProfile error: $e');
      return false;
    }
  }
}
