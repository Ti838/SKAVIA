import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/constants/database_tables.dart';
import '../../../../core/storage/local_cache_service.dart';
import '../../../../core/storage/remote_storage_datasource.dart';
import '../../../../core/utils/supabase_guard.dart';

part 'worker_profile_remote_datasource_portfolio.dart';
part 'worker_profile_remote_datasource_availability.dart';

/// Shared by the parts of [WorkerProfileRemoteDataSource].
abstract class _WorkerProfileRemoteDataSourceBase {
  _WorkerProfileRemoteDataSourceBase({SupabaseClient? supabase, this.storage})
    : _supabase = supabase ?? tryGetSupabaseClient();

  final SupabaseClient? _supabase;

  final RemoteStorageDataSource? storage;

  RemoteStorageDataSource get _effectiveStorage =>
      storage ?? RemoteStorageDataSource(supabaseClient: _supabase);

  Map<String, dynamic>? loadCachedDraft({String userId = ''}) {
    if (userId.isEmpty) return null;
    final draft = LocalCacheService.instance.get(
      WorkerProfileRemoteDataSource._draftCacheKey(userId),
    );
    if (draft is Map) {
      return Map<String, dynamic>.from(draft);
    }
    return null;
  }

  Future<String?> ensureWorkerProfileId(String userId) async {
    final client = _supabase;
    if (client == null || userId.isEmpty) return null;

    final existing = await client
        .from(DatabaseTables.workerProfiles)
        .select('worker_profile_id')
        .eq('user_id', userId)
        .maybeSingle();

    final existingId = existing?['worker_profile_id']?.toString();
    if (existingId != null && existingId.isNotEmpty) {
      return existingId;
    }

    final created = await client
        .from(DatabaseTables.workerProfiles)
        .upsert({
          'user_id': userId,
          'title': 'Trade Specialist',
          'working_area': 'All Dhaka City',
          'is_available': true,
          'updated_at': DateTime.now().toIso8601String(),
        }, onConflict: 'user_id')
        .select('worker_profile_id')
        .maybeSingle();
    return created?['worker_profile_id']?.toString();
  }

  /// Fetches active DB categories (with parent `branch_id`) and catalog `skills`.
  Future<
    ({List<Map<String, dynamic>> categories, List<Map<String, dynamic>> skills})
  >
  fetchCatalogSkillsAndCategories() async {
    final client = _supabase;
    if (client == null) {
      return (
        categories: const <Map<String, dynamic>>[],
        skills: const <Map<String, dynamic>>[],
      );
    }
    try {
      final results = await Future.wait<dynamic>([
        client
            .from(DatabaseTables.categories)
            .select('category_id, branch_id, name, slug')
            .eq('is_active', true)
            .order('name'),
        client
            .from(DatabaseTables.skills)
            .select('skill_id, category_id, name, description')
            .order('name'),
      ]);
      return (
        categories: List<Map<String, dynamic>>.from(results[0] as List),
        skills: List<Map<String, dynamic>>.from(results[1] as List),
      );
    } catch (e) {
      debugPrint('[WorkerProfileRemoteDataSource] Metadata fetch notice: $e');
      return (
        categories: const <Map<String, dynamic>>[],
        skills: const <Map<String, dynamic>>[],
      );
    }
  }

  Future<Map<String, dynamic>?> fetchWorkerProfile(String userId) async {
    final client = _supabase;
    if (client == null || userId.isEmpty) return null;
    try {
      final response = await client
          .from(DatabaseTables.workerProfiles)
          .select(
            'worker_profile_id, category_id, branch_id, title, expected_rate, '
            'years_experience, bio, working_area, verification_status, is_available, '
            'worker_skills(skill_id, proficiency_level, years_experience)',
          )
          .eq('user_id', userId)
          .maybeSingle();
      if (response == null) return null;
      final mapped = Map<String, dynamic>.from(response);

      final currentUserId = client.auth.currentSession?.user.id;
      if (currentUserId == userId) {
        try {
          final privateProfile = await client.rpc('get_my_private_profile');
          if (privateProfile is Map) {
            mapped['nid_status'] =
                privateProfile['verification_status']?.toString() ??
                'unverified';
          }
        } catch (_) {
          try {
            final legacyStatus = await client
                .from(DatabaseTables.users)
                .select('verification_status')
                .eq('user_id', userId)
                .maybeSingle();
            mapped['nid_status'] =
                legacyStatus?['verification_status']?.toString() ??
                'unverified';
          } catch (_) {
            // Worker profile data remains usable if private identity status is unavailable.
          }
        }
      }
      return mapped;
    } catch (e) {
      debugPrint('[WorkerProfileRemoteDataSource] Fetch error: $e');
      return null;
    }
  }

  Future<void> saveWorkerProfile({
    required String? userId,
    required String title,
    required double expectedRate,
    required String workingArea,
    required String bio,
    required bool isAvailable,
    String? categoryId,
    String? branchId,
    int experienceYears = 1,
    Set<String> selectedSkillIds = const {},
    bool nidUploaded = false,
    bool certUploaded = false,
  }) async {
    if (userId != null && userId.isNotEmpty) {
      LocalCacheService.instance.put(
        WorkerProfileRemoteDataSource._draftCacheKey(userId),
        {
          'title': title,
          'rate': expectedRate.toStringAsFixed(0),
          'workingArea': workingArea,
          'bio': bio,
          'isAvailable': isAvailable,
          'categoryId': categoryId,
          'branchId': branchId,
          'experienceYears': experienceYears,
          'selectedSkillIds': selectedSkillIds.toList(),
          'nidUploaded': nidUploaded,
          'certUploaded': certUploaded,
        },
      );
    }

    final client = _supabase;
    if (userId != null && client != null) {
      final wpRow = await client
          .from(DatabaseTables.workerProfiles)
          .upsert({
            'user_id': userId,
            if (categoryId != null && categoryId.isNotEmpty)
              'category_id': categoryId,
            if (branchId != null && branchId.isNotEmpty) 'branch_id': branchId,
            'title': title,
            'expected_rate': expectedRate,
            'years_experience': experienceYears,
            'working_area': workingArea,
            'bio': bio,
            'is_available': isAvailable,
            'updated_at': DateTime.now().toIso8601String(),
          }, onConflict: 'user_id')
          .select('worker_profile_id')
          .single();

      final wpId = wpRow['worker_profile_id']?.toString();
      if (wpId != null && wpId.isNotEmpty) {
        await saveWorkerSkills(
          workerProfileId: wpId,
          selectedSkillIds: selectedSkillIds,
          experienceYears: experienceYears,
        );
      }
    }
  }

  /// Synchronizes `worker_skills` join rows in PostgreSQL (`FR-B02`, `FR-C05`).
  Future<void> saveWorkerSkills({
    required String workerProfileId,
    required Set<String> selectedSkillIds,
    int experienceYears = 1,
  }) async {
    final client = _supabase;
    if (client == null || workerProfileId.isEmpty) return;

    await client
        .from(DatabaseTables.workerSkills)
        .delete()
        .eq('worker_profile_id', workerProfileId);

    if (selectedSkillIds.isEmpty) return;

    final rows = selectedSkillIds
        .map(
          (skillId) => {
            'worker_profile_id': workerProfileId,
            'skill_id': skillId,
            'proficiency_level': experienceYears >= 5
                ? 'Master'
                : (experienceYears >= 2 ? 'Expert' : 'Intermediate'),
            'years_experience': experienceYears,
          },
        )
        .toList();

    await client.from(DatabaseTables.workerSkills).insert(rows);
  }

  Future<String?> resolveWorkerUserId(String workerProfileId) async {
    final client = _supabase;
    if (client == null ||
        workerProfileId.isEmpty ||
        workerProfileId.startsWith('wp_')) {
      return null;
    }
    try {
      final wp = await client
          .from(DatabaseTables.workerProfiles)
          .select('user_id')
          .eq('worker_profile_id', workerProfileId)
          .maybeSingle();
      final uid = wp?['user_id']?.toString().trim();
      if (uid != null && uid.isNotEmpty) return uid;
    } catch (_) {}
    try {
      final pub = await client
          .from(DatabaseTables.marketplacePublicProfiles)
          .select('user_id')
          .eq('worker_profile_id', workerProfileId)
          .maybeSingle();
      final uid = pub?['user_id']?.toString().trim();
      if (uid != null && uid.isNotEmpty) return uid;
    } catch (_) {}
    return null;
  }

  /// Public read-only details for `WorkerProfileDetailScreen` (`FR-B10`):
  /// live skills, portfolio showcase, verified/submitted certificates metadata
  /// (never exposing private storage paths), and weekly availability slots.
  Future<Map<String, dynamic>> fetchPublicProfileDetails(
    String workerProfileId,
  ) async {
    final client = _supabase;
    if (client == null ||
        workerProfileId.isEmpty ||
        workerProfileId.startsWith('wp_')) {
      return const {};
    }

    try {
      final results = await Future.wait<dynamic>([
        client
            .from(DatabaseTables.workerSkills)
            .select('skills(name)')
            .eq('worker_profile_id', workerProfileId),
        client
            .from(DatabaseTables.portfolioItems)
            .select(
              'portfolio_id, title, description, image_url, project_date:created_at',
            )
            .eq('worker_profile_id', workerProfileId)
            .order('created_at', ascending: false)
            .limit(6),
        client
            .from(DatabaseTables.certificates)
            .select(
              'certificate_id, title, issuing_organization:issuing_authority, issue_date:issued_date, is_verified',
            )
            .eq('worker_profile_id', workerProfileId)
            .order('created_at', ascending: false)
            .limit(6),
        client
            .from(DatabaseTables.availabilitySlots)
            .select('day_of_week, start_time, end_time')
            .eq('worker_profile_id', workerProfileId)
            .eq('is_booked', false),
        resolveWorkerUserId(workerProfileId),
      ]);

      final skillRows = results[0] as List;
      final portfolioRows = results[1] as List;
      final certRows = results[2] as List;
      final slotRows = results[3] as List;
      final workerUserId = results[4] as String?;

      final liveSkills = skillRows
          .map((row) => row['skills']?['name']?.toString() ?? '')
          .where((s) => s.isNotEmpty)
          .toList();

      return {
        if (workerUserId != null && workerUserId.isNotEmpty)
          'workerUserId': workerUserId,
        'skills': liveSkills,
        'portfolio': List<Map<String, dynamic>>.from(portfolioRows),
        'certificates': List<Map<String, dynamic>>.from(certRows),
        'slots': WorkerProfileRemoteDataSource.slotsWithDayNames(slotRows),
      };
    } catch (e) {
      debugPrint(
        '[WorkerProfileRemoteDataSource] Public profile details notice: $e',
      );
      return const {};
    }
  }
}

/// Remote datasource managing Worker Trade Profile, Category/Skills (`worker_skills`),
/// Work Samples (`portfolio_items`), Trade Certificates (`certificates`), and
/// Weekly Shift Availability (`availability_slots`).
class WorkerProfileRemoteDataSource extends _WorkerProfileRemoteDataSourceBase
    with
        _WorkerProfileRemoteDataSourcePortfolio,
        _WorkerProfileRemoteDataSourceAvailability {
  WorkerProfileRemoteDataSource({super.supabase, super.storage});

  static String _draftCacheKey(String userId) => userId.isEmpty
      ? 'worker_edit_profile_draft_v1'
      : 'worker_edit_profile_draft_${userId}_v1';

  static String _portfolioCacheKey(String userId) => userId.isEmpty
      ? 'worker_portfolio_items_v1'
      : 'worker_portfolio_items_${userId}_v1';

  static String _availabilityCacheKey(String userId) => userId.isEmpty
      ? 'worker_availability_prefs_v1'
      : 'worker_availability_prefs_${userId}_v1';

  /// Extracts inline `| Skills: ...` suffix from stored portfolio descriptions.
  static ({String description, List<String> skills}) parseSkillsFromDescription(
    String rawDescription,
  ) {
    final idx = rawDescription.lastIndexOf('| Skills:');
    if (idx < 0) {
      return (description: rawDescription.trim(), skills: const <String>[]);
    }
    final cleanDesc = rawDescription.substring(0, idx).trim();
    final rawTags = rawDescription.substring(idx + 9).trim();
    final skills = rawTags
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    return (description: cleanDesc, skills: skills);
  }

  // ---------------------------------------------------------------------------
  // Weekly Availability Slots (`availability_slots`)
  // ---------------------------------------------------------------------------

  /// `availability_slots.day_of_week` is an integer, 0 = Sunday to 6 = Saturday.
  static const List<String> weekdayNames = [
    'Sunday',
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
  ];

  /// Replaces the stored day number with its name for display.
  static List<Map<String, dynamic>> slotsWithDayNames(List<dynamic> rows) => [
    for (final row in rows.whereType<Map>())
      {
        ...Map<String, dynamic>.from(row),
        'day_of_week':
            weekdayNames.elementAtOrNull(
              (row['day_of_week'] as num?)?.toInt() ?? 7,
            ) ??
            '',
      },
  ];

  /// Rows to store for the selected days and shifts.
  static List<Map<String, dynamic>> buildSlotRows({
    required String workerProfileId,
    required Map<String, bool> days,
    required Map<String, bool> slots,
  }) => [
    for (final day in days.entries)
      if (day.value && weekdayNames.contains(day.key))
        for (final slot in slots.entries)
          if (slot.value && shiftTimeWindows.containsKey(slot.key))
            {
              'worker_profile_id': workerProfileId,
              'day_of_week': weekdayNames.indexOf(day.key),
              'start_time': shiftTimeWindows[slot.key]!.$1,
              'end_time': shiftTimeWindows[slot.key]!.$2,
              'is_booked': false,
            },
  ];

  static const Map<String, (String start, String end)> shiftTimeWindows = {
    'Morning (08:00 AM – 12:00 PM)': ('08:00:00', '12:00:00'),
    'Afternoon (12:00 PM – 05:00 PM)': ('12:00:00', '17:00:00'),
    'Evening (05:00 PM – 09:00 PM)': ('17:00:00', '21:00:00'),
    'Late Night (09:00 PM – 12:00 AM)': ('21:00:00', '23:59:00'),
  };
}
