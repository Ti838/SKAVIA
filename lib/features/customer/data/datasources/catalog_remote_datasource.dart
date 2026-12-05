import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/utils/category_resolver.dart';
import '../../../../core/utils/supabase_guard.dart';
import '../../../../core/constants/database_tables.dart';
import '../models/branch_model.dart';
import '../models/category_model.dart';
import '../models/service_model.dart';
import '../models/specialist_search_result.dart';

class CatalogRemoteDataSource {
  final SupabaseClient? _client;

  CatalogRemoteDataSource([this._client]);

  SupabaseClient? get _supabase => _client ?? tryGetSupabaseClient();

  /// Fetch all active canonical Specialization Branches (`HOME`, `TECH`, etc.).
  Future<List<BranchModel>> getBranches() async {
    final client = _supabase;
    if (client == null) {
      return BranchModel.defaultBranches;
    }

    final response = await client
        .from(DatabaseTables.branches)
        .select('branch_id, name, code, description, is_active')
        .eq('is_active', true)
        .order('name');

    final list = (response as List<dynamic>)
        .map((json) => BranchModel.fromJson(json as Map<String, dynamic>))
        .toList();
    return list;
  }

  /// Fetch all active categories strictly from Supabase when connected.
  /// Throws on network/DB failure so the UI displays a genuine error state.
  Future<List<CategoryModel>> getCategories({String? branchId}) async {
    final client = _supabase;
    if (client == null) {
      if (branchId != null && branchId.isNotEmpty && branchId != 'all') {
        return CategoryModel.defaultCategories
            .where((c) => c.branchId == branchId || c.branchCode == branchId)
            .toList();
      }
      return CategoryModel.defaultCategories;
    }

    var query = client
        .from(DatabaseTables.categories)
        .select('*, branches(code)')
        .eq('is_active', true);

    if (branchId != null && branchId.isNotEmpty && branchId != 'all') {
      query = query.eq('branch_id', branchId);
    }

    final response = await query.order('name');

    final List<dynamic> data = response as List<dynamic>;
    return data
        .map((json) => CategoryModel.fromJson(json as Map<String, dynamic>))
        .toList();
  }

  /// Fetch services for a specific category, branch categories, or all services.
  /// Never fabricates fallback services when an authentic DB category has 0 rows.
  Future<List<ServiceModel>> getServices({
    String? categoryId,
    List<String>? allowedCategoryIds,
  }) async {
    final client = _supabase;
    if (client == null) {
      return const [];
    }

    String? dbCategoryUuid;
    if (categoryId != null && categoryId.isNotEmpty && categoryId != 'all') {
      dbCategoryUuid = await CategoryResolver.resolveCategoryUuid(
        client,
        categoryId,
      );
      if (dbCategoryUuid == null) {
        return const [];
      }
    }

    var query = client.from(DatabaseTables.services).select();
    if (dbCategoryUuid != null) {
      query = query.eq('category_id', dbCategoryUuid);
    } else if (allowedCategoryIds != null && allowedCategoryIds.isNotEmpty) {
      query = query.inFilter('category_id', allowedCategoryIds);
    }
    final response = await query.order('name');
    final List<dynamic> data = response as List<dynamic>;
    return data
        .map((json) => ServiceModel.fromJson(json as Map<String, dynamic>))
        .toList();
  }

  /// Search services by name or description strictly against Supabase when connected.
  Future<List<ServiceModel>> searchServices(String queryText) async {
    final query = queryText.trim();
    if (query.isEmpty) {
      return getServices();
    }

    final client = _supabase;
    if (client == null) {
      return const [];
    }

    final safeQuery = query.replaceAll(',', ' ');
    final response = await client
        .from(DatabaseTables.services)
        .select()
        .or('name.ilike.%$safeQuery%,description.ilike.%$safeQuery%')
        .order('name')
        .limit(30);

    final List<dynamic> data = response as List<dynamic>;
    return data
        .map((json) => ServiceModel.fromJson(json as Map<String, dynamic>))
        .toList();
  }

  /// Filtered & ranked specialist discovery (`FR-D01`–`FR-D05`).
  Future<List<SpecialistSearchResult>> searchSpecialists({
    String query = '',
    String? branchId,
    String? categoryId,
    String? workingArea,
    bool availableOnly = false,
    bool verifiedOnly = false,
    double minRating = 0.0,
    double? maxRate,
    int limit = 25,
  }) async {
    final client = _supabase;
    if (client == null) {
      return const [];
    }

    var dbQuery = client.from(DatabaseTables.workerProfiles).select(
      'worker_profile_id, user_id, branch_id, category_id, title, bio, working_area, '
      'expected_rate, years_experience, rating_average, total_reviews, completed_jobs, '
      'verification_status, is_available, '
      'users(full_name, avatar_url), '
      'branches(code, name), '
      'categories(name), '
      'worker_skills(skills(name))',
    );

    if (branchId != null && branchId.isNotEmpty && branchId != 'all') {
      dbQuery = dbQuery.eq('branch_id', branchId);
    }

    if (categoryId != null && categoryId.isNotEmpty && categoryId != 'all') {
      final dbCatUuid = await CategoryResolver.resolveCategoryUuid(
        client,
        categoryId,
      );
      if (dbCatUuid == null) return const [];
      dbQuery = dbQuery.eq('category_id', dbCatUuid);
    }

    if (availableOnly) {
      dbQuery = dbQuery.eq('is_available', true);
    }
    if (verifiedOnly) {
      dbQuery = dbQuery.eq('verification_status', 'Verified');
    }
    if (minRating > 0) {
      dbQuery = dbQuery.gte('rating_average', minRating);
    }
    if (maxRate != null && maxRate > 0) {
      dbQuery = dbQuery.lte('expected_rate', maxRate);
    }
    if (workingArea != null &&
        workingArea.trim().isNotEmpty &&
        workingArea != 'All') {
      dbQuery = dbQuery.ilike('working_area', '%${workingArea.trim()}%');
    }

    final rawRows = await dbQuery
        .order('rating_average', ascending: false)
        .limit(limit * 2);

    final needle = query.trim().toLowerCase();
    final results = <SpecialistSearchResult>[];

    for (final raw in rawRows as List<dynamic>) {
      final row = raw as Map<String, dynamic>;
      final userObj = row['users'];
      final userMap = userObj is Map
          ? Map<String, dynamic>.from(userObj)
          : null;
      final branchObj = row['branches'];
      final branchMap = branchObj is Map
          ? Map<String, dynamic>.from(branchObj)
          : null;
      final catObj = row['categories'];
      final catMap = catObj is Map ? Map<String, dynamic>.from(catObj) : null;

      final skillNames = <String>[];
      final rawWs = row['worker_skills'];
      if (rawWs is List) {
        for (final ws in rawWs) {
          if (ws is Map && ws['skills'] is Map) {
            final sName = ws['skills']['name']?.toString().trim();
            if (sName != null && sName.isNotEmpty) {
              skillNames.add(sName);
            }
          }
        }
      }

      final fullName = userMap?['full_name']?.toString().trim() ?? 'Specialist';
      final title = row['title']?.toString().trim() ?? 'Trade Specialist';
      final bio = row['bio']?.toString().trim() ?? '';
      final area = row['working_area']?.toString().trim() ?? 'Dhaka';

      if (needle.isNotEmpty) {
        final haystack = [
          fullName,
          title,
          bio,
          area,
          catMap?['name']?.toString() ?? '',
          branchMap?['name']?.toString() ?? '',
          ...skillNames,
        ].join(' ').toLowerCase();
        if (!haystack.contains(needle)) continue;
      }

      results.add(
        SpecialistSearchResult(
          workerProfileId: row['worker_profile_id']?.toString() ?? '',
          userId: row['user_id']?.toString() ?? '',
          fullName: fullName,
          avatarUrl: userMap?['avatar_url']?.toString() ?? '',
          title: title,
          bio: bio,
          workingArea: area,
          branchId: row['branch_id']?.toString(),
          branchCode: branchMap?['code']?.toString(),
          branchName: branchMap?['name']?.toString(),
          categoryId: row['category_id']?.toString(),
          categoryName: catMap?['name']?.toString(),
          expectedRate: (row['expected_rate'] as num?)?.toDouble() ?? 0.0,
          ratingAverage: (row['rating_average'] as num?)?.toDouble() ?? 0.0,
          totalReviews: (row['total_reviews'] as num?)?.toInt() ?? 0,
          completedJobs: (row['completed_jobs'] as num?)?.toInt() ?? 0,
          experienceYears: (row['years_experience'] as num?)?.toInt() ?? 0,
          isVerified:
              (row['verification_status']?.toString() ?? '').toLowerCase() ==
              'verified',
          isAvailable: row['is_available'] == true,
          skills: skillNames,
        ),
      );
      if (results.length >= limit) break;
    }

    // Rank Verified + Available + Rating + Completed Jobs (`FR-D05`)
    results.sort((a, b) {
      if (a.isVerified != b.isVerified) return a.isVerified ? -1 : 1;
      if (a.isAvailable != b.isAvailable) return a.isAvailable ? -1 : 1;
      final rateCmp = b.ratingAverage.compareTo(a.ratingAverage);
      if (rateCmp != 0) return rateCmp;
      return b.completedJobs.compareTo(a.completedJobs);
    });

    return results;
  }
}
