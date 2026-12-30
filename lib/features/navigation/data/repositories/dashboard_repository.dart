import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/utils/booking_notes.dart';
import '../../../../core/storage/local_cache_service.dart';
import '../../../../core/utils/category_resolver.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/supabase_guard.dart';
import '../../../../core/utils/worker_placeholder.dart';
import '../../../customer/data/models/requirement_model.dart';
import '../../../customer/domain/requirement_post_rules.dart';
import '../models/dashboard_stats_models.dart';

export '../models/dashboard_stats_models.dart';

/// Repository responsible for dashboard data aggregation across roles, active bookings,
/// worker metrics, business operations, live requirement feeds, and notification badges.
class DashboardRepository {
  final SupabaseClient? _injectedClient;

  DashboardRepository({SupabaseClient? client}) : _injectedClient = client;

  SupabaseClient? get _client => _injectedClient ?? tryGetSupabaseClient();

  /// Goes up each time a home query fails. The queries answer with empty data,
  /// so the screen compares this to tell "nothing there" from "not loaded".
  int loadFailures = 0;

  Future<String?> _getServiceRequestContactPhone(
    SupabaseClient client,
    String requestId, {
    String? legacyContactUserId,
  }) async {
    try {
      final contact = await client.rpc(
        'get_service_request_contact_phone',
        params: {'p_service_request_id': requestId},
      );
      if (contact is String && contact.isNotEmpty) return contact;
      return null;
    } catch (_) {
      // Old app clients and pending schema deploys can use the scoped legacy
      // row policy. After migration, the phone column privilege blocks this.
      if (legacyContactUserId == null || legacyContactUserId.isEmpty) {
        return null;
      }
      try {
        final row = await client
            .from('users')
            .select('phone')
            .eq('user_id', legacyContactUserId)
            .maybeSingle();
        return row?['phone']?.toString();
      } catch (_) {
        return null;
      }
    }
  }

  /// The other person's phone number, if the booking allows sharing it.
  Future<String?> getBookingContactPhone(
    String requestId, {
    String? otherPartyId,
  }) async {
    final client = _client;
    if (client == null) return null;
    return _getServiceRequestContactPhone(
      client,
      requestId,
      legacyContactUserId: otherPartyId,
    );
  }

  /// Loads the client's most recent booking that is not finished.
  Future<Map<String, dynamic>?> getActiveClientBooking(String userId) async {
    final client = _client;
    if (client == null) return null;
    try {
      final res = await client
          .from('service_requests')
          .select(
            'service_request_id, agreed_price, service_notes, scheduled_at, status, '
            'worker_profiles ( user_id, title, rating_average, total_reviews, users ( full_name, avatar_url ) )',
          )
          .eq('client_id', userId)
          .inFilter('status', [
            'Requested',
            'AwaitingPayment',
            'Accepted',
            'In Progress',
          ])
          .order('scheduled_at', ascending: false)
          .limit(1)
          .maybeSingle();
      if (res == null) return null;

      final booking = Map<String, dynamic>.from(res);
      final workerRow = booking['worker_profiles'];
      final workerUserId = workerRow is Map
          ? workerRow['user_id']?.toString()
          : null;
      final contactPhone = await _getServiceRequestContactPhone(
        client,
        booking['service_request_id']?.toString() ?? '',
        legacyContactUserId: workerUserId,
      );
      if (contactPhone != null && workerRow is Map) {
        final worker = Map<String, dynamic>.from(workerRow);
        final userRow = worker['users'];
        final user = userRow is Map
            ? Map<String, dynamic>.from(userRow)
            : <String, dynamic>{};
        user['phone'] = contactPhone;
        worker['users'] = user;
        booking['worker_profiles'] = worker;
      }
      return booking;
    } catch (e) {
      loadFailures++;
      debugPrint('[DashboardRepository] getActiveClientBooking error: $e');
      return null;
    }
  }

  /// Fetches basic user profile record (full_name, avatar, cover, active role mode, location).
  Future<Map<String, dynamic>?> getUserProfileRecord(String userId) async {
    final client = _client;
    if (client == null) return null;
    try {
      Map<String, dynamic>? res;
      try {
        final profileResponse = await client.rpc('get_my_private_profile');
        if (profileResponse is Map) {
          res = Map<String, dynamic>.from(profileResponse);
        }
      } catch (_) {
        // Keep the app compatible until the new schema migration is applied.
        res = await client
            .from('users')
            .select(
              'user_id, full_name, avatar_url, cover_url, active_mode, location, account_status, status',
            )
            .eq('user_id', userId)
            .maybeSingle();
      }
      if (res?['user_id']?.toString() != userId) return null;

      if (res != null && res['active_mode'] != null) {
        final mode = res['active_mode'].toString();
        LocalCacheService.instance.put(
          '${AppConstants.userModeStorageKey}_$userId',
          mode,
        );
        LocalCacheService.instance.put(AppConstants.userModeStorageKey, mode);
        try {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString(
            '${AppConstants.userModeStorageKey}_$userId',
            mode,
          );
          await prefs.setString(AppConstants.userModeStorageKey, mode);
        } catch (_) {
          loadFailures++;
        }
      }
      return res;
    } catch (e) {
      loadFailures++;
      debugPrint('[DashboardRepository] getUserProfileRecord error: $e');
      return null;
    }
  }

  /// Resolves which customer-facing workspaces this user has legitimately enrolled in.
  Future<AuthorizedRoleSummary> getAuthorizedRoles(String userId) async {
    final client = _client;
    if (client == null) {
      return const AuthorizedRoleSummary();
    }

    bool hasCustomer = true;
    bool hasEnterprise = false;
    bool hasWorker = false;
    String? customerType;

    try {
      final rolesRes = await client
          .from('user_roles')
          .select('roles(role_name)')
          .eq('user_id', userId);
      for (final row in (rolesRes as List)) {
        final name = (row['roles'] as Map?)?['role_name']?.toString() ?? '';
        if (name == 'Worker') hasWorker = true;
        if (name == 'Business Client' || name == 'Organization') {
          hasEnterprise = true;
          customerType ??= name;
        }
        if (name == 'Individual Customer') hasCustomer = true;
      }
    } catch (e) {
      loadFailures++;
      debugPrint(
        '[DashboardRepository] getAuthorizedRoles user_roles error: $e',
      );
    }

    try {
      final cust = await client
          .from('customer_profiles')
          .select('customer_type, company_name')
          .eq('user_id', userId)
          .maybeSingle();
      if (cust != null) {
        final cType = cust['customer_type']?.toString();
        if (cType != null && cType.isNotEmpty) {
          customerType = cType;
          if (cType == 'Business Client' || cType == 'Organization') {
            hasEnterprise = true;
          }
        }
      }
    } catch (e) {
      loadFailures++;
      debugPrint(
        '[DashboardRepository] getAuthorizedRoles customer_profiles error: $e',
      );
    }

    try {
      final wp = await client
          .from('worker_profiles')
          .select(
            'worker_profile_id, title, verification_status, expected_rate, '
            'category_id',
          )
          .eq('user_id', userId)
          .maybeSingle();
      if (wp != null && enrolsAsWorker(wp)) hasWorker = true;
    } catch (e) {
      loadFailures++;
      debugPrint(
        '[DashboardRepository] getAuthorizedRoles worker_profiles error: $e',
      );
    }

    return AuthorizedRoleSummary(
      hasCustomer: hasCustomer,
      hasEnterprise: hasEnterprise,
      hasWorker: hasWorker,
      customerType: customerType,
    );
  }

  /// Fetches real Business Client / Organization operational stats.
  Future<DashboardBusinessStats> getBusinessStats(String userId) async {
    final client = _client;
    if (client == null) return const DashboardBusinessStats();

    String customerType = 'Business Client';
    String? companyName;
    List<Map<String, dynamic>> projects = [];
    int openReqCount = 0;

    try {
      final cust = await client
          .from('customer_profiles')
          .select('customer_type, company_name')
          .eq('user_id', userId)
          .maybeSingle();
      if (cust != null) {
        customerType = cust['customer_type']?.toString() ?? customerType;
        companyName = cust['company_name']?.toString();
      }
    } catch (_) {
      loadFailures++;
    }

    try {
      final projRes = await client
          .from('projects')
          .select('project_id, title, status, total_budget, created_at')
          .eq('client_id', userId)
          .order('created_at', ascending: false);
      projects = List<Map<String, dynamic>>.from(projRes);
    } catch (_) {
      loadFailures++;
    }

    try {
      final reqRes = await client
          .from('requirements')
          .select('requirement_id')
          .eq('submitted_by', userId)
          .eq('status', 'Open')
          .not('title', 'like', RequirementPostRules.updateTitlePattern);
      openReqCount = (reqRes as List).length;
    } catch (_) {
      loadFailures++;
    }

    return DashboardBusinessStats(
      customerType: customerType,
      companyName: companyName,
      activeProjectsCount: projects
          .where((p) => (p['status']?.toString() ?? '') != 'Completed')
          .length,
      openRequirementsCount: openReqCount,
      // The count above covers every project; the home lists the newest five.
      projects: projects.take(5).toList(),
    );
  }

  /// Fetches worker metrics including completed jobs, verified reviews, earnings,
  /// active job, and live incoming requests.
  Future<DashboardWorkerStats> getWorkerStats(String userId) async {
    final client = _client;
    if (client == null) return DashboardWorkerStats.empty();
    try {
      final workerProfile = await client
          .from('worker_profiles')
          .select(
            'worker_profile_id, completed_jobs, rating_average, total_reviews, '
            'is_available, verification_status',
          )
          .eq('user_id', userId)
          .maybeSingle();

      if (workerProfile == null) {
        return DashboardWorkerStats.empty();
      }

      final wpId = workerProfile['worker_profile_id'];
      final jobs = (workerProfile['completed_jobs'] as num?)?.toInt() ?? 0;
      final totalReviews =
          (workerProfile['total_reviews'] as num?)?.toInt() ?? 0;
      final rawRating =
          (workerProfile['rating_average'] as num?)?.toDouble() ?? 0.0;
      // Strict Real Data Policy: never expose a rating when 0 verified reviews exist
      final rating = totalReviews > 0 ? rawRating : 0.0;
      final available = workerProfile['is_available'] as bool? ?? false;
      final verificationStatus =
          workerProfile['verification_status']?.toString() ?? 'Unverified';

      double earningsSum = 0.0;
      try {
        final earningsRes = await client
            .from('worker_earnings')
            .select('amount')
            .eq('worker_profile_id', wpId)
            .inFilter('status', ['Available', 'Withdrawn']);

        for (final row in earningsRes) {
          earningsSum += (row['amount'] as num?)?.toDouble() ?? 0.0;
        }
      } catch (_) {
        loadFailures++;
      }

      List<Map<String, dynamic>> requests = [];
      try {
        final requestsRes = await client
            .from('service_requests')
            .select(
              'service_request_id, client_id, agreed_price, service_notes, scheduled_at, status, '
              'requirements(location, title), users!client_id(full_name)',
            )
            .eq('worker_profile_id', wpId)
            .eq('status', 'Requested')
            .order('scheduled_at', ascending: false)
            .limit(5);
        requests = List<Map<String, dynamic>>.from(requestsRes).map((row) {
          final normalized = Map<String, dynamic>.from(row);
          final reqMap = row['requirements'] as Map<String, dynamic>?;
          final userMap = row['users'] as Map<String, dynamic>?;
          final booked = splitBookingNotes(row['service_notes']);
          normalized['service_notes'] = booked.notes;
          normalized['location'] =
              reqMap?['location']?.toString() ?? booked.address;
          normalized['title'] =
              reqMap?['title']?.toString() ?? 'Service Request';
          normalized['client_name'] =
              userMap?['full_name']?.toString() ?? 'Client';
          return normalized;
        }).toList();
      } catch (e) {
        loadFailures++;
        debugPrint('[DashboardRepository] incoming requests notice: $e');
      }

      Map<String, dynamic>? activeJob;
      try {
        final activeRes = await client
            .from('service_requests')
            .select(
              'service_request_id, agreed_price, service_notes, scheduled_at, status, '
              'requirements(location, title), users!client_id(full_name)',
            )
            .eq('worker_profile_id', wpId)
            .inFilter('status', ['Accepted', 'In Progress'])
            .order('scheduled_at', ascending: false)
            .limit(1)
            .maybeSingle();
        if (activeRes != null) {
          final reqMap = activeRes['requirements'] as Map<String, dynamic>?;
          final userMap = activeRes['users'] as Map<String, dynamic>?;
          final clientPhone = await _getServiceRequestContactPhone(
            client,
            activeRes['service_request_id']?.toString() ?? '',
            legacyContactUserId: activeRes['client_id']?.toString(),
          );
          final booked = splitBookingNotes(activeRes['service_notes']);
          activeJob = {
            ...activeRes,
            'service_notes': booked.notes,
            'location': reqMap?['location']?.toString() ?? booked.address,
            'title': reqMap?['title']?.toString() ?? 'Active Job',
            'client_name': userMap?['full_name']?.toString() ?? 'Client',
            'client_phone': clientPhone,
          };
        }
      } catch (_) {
        loadFailures++;
      }

      return DashboardWorkerStats(
        completedJobs: jobs,
        totalReviews: totalReviews,
        ratingAverage: rating,
        isAvailable: available,
        verificationStatus: verificationStatus,
        totalEarnings: earningsSum,
        incomingRequests: requests,
        activeJob: activeJob,
      );
    } catch (e) {
      loadFailures++;
      debugPrint('[DashboardRepository] getWorkerStats error: $e');
      return DashboardWorkerStats.empty();
    }
  }

  /// Fetches open job requirements for customer dashboard preview.
  /// Leaves out [excludeUserId]'s own posts and worker updates.
  Future<List<JobRequirementItem>> getOpenRequirements({
    required String excludeUserId,
    int limit = 5,
  }) async {
    final client = _client;
    if (client == null) return [];
    try {
      final reqRes = await client
          .from('requirements')
          .select(
            'requirement_id, title, description, location, budget, status, '
            'urgency, requirement_type, created_at, category_id, submitted_by, '
            'categories(name, slug), users!submitted_by(full_name)',
          )
          .eq('status', 'Open')
          .neq('submitted_by', excludeUserId)
          .not('title', 'like', RequirementPostRules.updateTitlePattern)
          .order('created_at', ascending: false)
          .limit(limit);

      final List<JobRequirementItem> items = [];
      for (final row in reqRes) {
        final catMap = row['categories'] as Map<String, dynamic>?;
        final userMap = row['users'] as Map<String, dynamic>?;
        final rawCatId = row['category_id']?.toString() ?? '';
        final catName =
            catMap?['name']?.toString() ??
            (rawCatId.isNotEmpty
                ? CategoryResolver.displayName(rawCatId)
                : 'General');
        final rawUrgency = row['urgency']?.toString() ?? 'Medium';
        final urgency = rawUrgency == 'Medium' ? 'Standard' : rawUrgency;
        final reqType = (row['requirement_type']?.toString() ?? 'Simple')
            .toLowerCase();
        final budget = (row['budget'] as num?)?.toDouble() ?? 0.0;
        final createdAt = DateTime.tryParse(
          row['created_at']?.toString() ?? '',
        );

        items.add(
          JobRequirementItem(
            id: row['requirement_id']?.toString() ?? '',
            title: row['title']?.toString() ?? 'Requirement',
            category: catName,
            categoryId: rawCatId,
            description: RequirementPostRules.splitDescription(
              row['description']?.toString() ?? '',
            ).text,
            location: row['location']?.toString() ?? '',
            budgetMin: budget,
            budgetMax: budget,
            urgency: urgency,
            postType: reqType == 'update'
                ? 'Professional Update'
                : (reqType == 'complex' ? 'Service Request' : 'Job'),
            timeAgo: createdAt != null ? Formatters.timeAgo(createdAt) : '',
            clientName: userMap?['full_name']?.toString() ?? 'SKAVIA Member',
          ),
        );
      }
      return items;
    } catch (e) {
      loadFailures++;
      debugPrint('[DashboardRepository] getOpenRequirements error: $e');
      return [];
    }
  }

  /// Checks if current user has any unread notifications.
  Future<bool> hasUnreadNotifications(String userId) async {
    final client = _client;
    if (client == null) return false;
    try {
      final notifRes = await client
          .from('notifications')
          .select('notification_id')
          .eq('user_id', userId)
          .eq('is_read', false)
          .limit(1);
      if ((notifRes as List).isNotEmpty) return true;
      final userNotifRes = await client
          .from('user_notifications')
          .select('id')
          .eq('user_id', userId)
          .eq('is_read', false)
          .limit(1);
      return (userNotifRes as List).isNotEmpty;
    } catch (e) {
      debugPrint('[DashboardRepository] hasUnreadNotifications error: $e');
      return false;
    }
  }

  /// Updates active user mode ('customer' / 'business' / 'worker') in database.
  Future<void> updateActiveMode(String userId, String mode) async {
    final normalizedMode = mode == 'client'
        ? 'customer'
        : (mode == 'enterprise' ? 'business' : mode);
    await LocalCacheService.instance.putPersisted(
      '${AppConstants.userModeStorageKey}_$userId',
      normalizedMode,
    );
    await LocalCacheService.instance.putPersisted(
      AppConstants.userModeStorageKey,
      normalizedMode,
    );
    final client = _client;
    if (client == null || userId.isEmpty) return;
    try {
      await client
          .from('users')
          .update({'active_mode': normalizedMode})
          .eq('user_id', userId);
    } catch (e) {
      debugPrint('[DashboardRepository] updateActiveMode error: $e');
    }
  }

  /// Toggles worker online availability. Returns `true` if persisted cleanly.
  Future<bool> updateWorkerAvailability(String userId, bool isAvailable) async {
    final client = _client;
    if (client == null || userId.isEmpty) return false;
    try {
      final row = await client
          .from('worker_profiles')
          .update({'is_available': isAvailable})
          .eq('user_id', userId)
          .select('worker_profile_id')
          .maybeSingle();
      return row != null;
    } catch (e) {
      debugPrint('[DashboardRepository] updateWorkerAvailability error: $e');
      return false;
    }
  }

  /// Counts available verified/active marketplace specialists for the live map preview.
  Future<int> getAvailableSpecialistCount() async {
    final client = _client;
    if (client == null) return 0;
    try {
      final selfUserId = currentAppUserId()?.trim();
      var query = client
          .from('marketplace_public_profiles')
          .select('worker_profile_id, user_id')
          .eq('is_available', true);
      if (selfUserId != null && selfUserId.isNotEmpty) {
        query = query.neq('user_id', selfUserId);
      }
      final rows = await query.limit(100);
      return (rows as List).length;
    } catch (e) {
      loadFailures++;
      debugPrint('[DashboardRepository] getAvailableSpecialistCount error: $e');
      return 0;
    }
  }
}
