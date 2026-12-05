import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/constants/database_tables.dart';
import '../../../../core/utils/category_resolver.dart';
import '../../../../core/utils/uuid_util.dart';
import '../../domain/entities/match_result_entity.dart';
import '../../domain/services/matching_scoring_engine.dart';

/// State Controller managing candidate matches evaluation and ranking
/// for Customer & Business Client requirements (SRS Section 3.1.G).
/// Queries ONLY real registered workers from the Supabase database.
class MatchingController extends ChangeNotifier {
  List<MatchResultEntity> _matches = [];
  bool _isLoading = false;
  String? _errorMessage;
  String? _currentRequirementId;

  List<MatchResultEntity> get matches => _matches;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  String? get currentRequirementId => _currentRequirementId;

  SupabaseClient? get _supabase {
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  /// Evaluates and ranks genuine candidate workers from the database for a given requirement.
  Future<void> findMatches({
    required String requirementId,
    required String requirementZone,
    required double clientBudget,
    String? categoryId,
    String? categoryName,
    List<String> requiredSkills = const [],
  }) async {
    _isLoading = true;
    _errorMessage = null;
    _currentRequirementId = requirementId;
    _matches = [];
    notifyListeners();

    try {
      final List<Map<String, dynamic>> rawWorkers = [];
      final resolvedRequiredSkills = <String>{
        ...requiredSkills.map((s) => s.trim()).where((s) => s.isNotEmpty),
      };

      final client = _supabase;
      if (client != null) {
        if (UuidUtil.isValidUuid(requirementId)) {
          try {
            final reqSkillRows = await client
                .from(DatabaseTables.requirementSkills)
                .select('skills(name)')
                .eq('requirement_id', requirementId);
            for (final r in (reqSkillRows as List)) {
              final sname = r['skills']?['name']?.toString().trim() ?? '';
              if (sname.isNotEmpty) resolvedRequiredSkills.add(sname);
            }
            if (resolvedRequiredSkills.isEmpty) {
              final analysisRow = await client
                  .from(DatabaseTables.requirementAnalyses)
                  .select('candidate_skills')
                  .eq('requirement_id', requirementId)
                  .order('created_at', ascending: false)
                  .limit(1)
                  .maybeSingle();
              final cand = analysisRow?['candidate_skills'];
              if (cand is List) {
                for (final c in cand) {
                  final s = c?.toString().trim() ?? '';
                  if (s.isNotEmpty) resolvedRequiredSkills.add(s);
                }
              }
            }
          } catch (e) {
            debugPrint('[MatchingController] req skills lookup notice: $e');
          }
        }

        final resolvedCategoryUuid = await CategoryResolver.resolveCategoryUuid(
          client,
          categoryId,
        );
        List<dynamic> response;
        if (resolvedCategoryUuid == null || resolvedCategoryUuid.isEmpty) {
          try {
            response = await client
                .from('marketplace_public_profiles')
                .select(
                  'worker_profile_id, user_id, display_name, avatar_url, title, '
                  'bio, location, expected_rate, verification_status, '
                  'rating_average, completed_jobs, is_available',
                )
                .eq('is_available', true)
                .limit(50);
          } catch (_) {
            response = await client
                .from('worker_profiles')
                .select(
                  'worker_profile_id, user_id, title, bio, location, working_area, '
                  'expected_rate, verification_status, rating_average, total_reviews, '
                  'completed_jobs, years_experience, is_available, users ( full_name, avatar_url )',
                )
                .eq('is_available', true)
                .limit(50);
          }
        } else {
          response = await client
              .from('worker_profiles')
              .select(
                'worker_profile_id, user_id, title, bio, location, working_area, '
                'expected_rate, verification_status, rating_average, total_reviews, '
                'completed_jobs, years_experience, is_available, users ( full_name, avatar_url )',
              )
              .eq('is_available', true)
              .eq('category_id', resolvedCategoryUuid)
              .limit(50);
        }

        if (response.isNotEmpty) {
          final workerIds = response
              .map((r) => r['worker_profile_id']?.toString() ?? '')
              .where((id) => id.isNotEmpty)
              .toList();
          final Map<String, List<String>> workerSkillsMap = {};
          if (workerIds.isNotEmpty) {
            try {
              final skillRows = await client
                  .from(DatabaseTables.workerSkills)
                  .select('worker_profile_id, skills(name)')
                  .inFilter('worker_profile_id', workerIds);
              for (final sRow in (skillRows as List)) {
                final wpId = sRow['worker_profile_id']?.toString() ?? '';
                final sName = sRow['skills']?['name']?.toString().trim() ?? '';
                if (wpId.isNotEmpty && sName.isNotEmpty) {
                  workerSkillsMap.putIfAbsent(wpId, () => []).add(sName);
                }
              }
            } catch (e) {
              debugPrint('[MatchingController] worker_skills notice: $e');
            }
          }

          for (final row in response) {
            final usersData = row['users'] as Map<String, dynamic>?;
            final hasTotalReviews = (row as Map).containsKey('total_reviews');
            final totalReviews = (row['total_reviews'] as num?)?.toInt() ?? 0;
            final rawRating =
                (row['rating_average'] as num?)?.toDouble() ?? 0.0;
            final effectiveRating = hasTotalReviews
                ? (totalReviews > 0 ? rawRating : 0.0)
                : rawRating;
            final verificationStatus =
                row['verification_status']?.toString() ?? 'Unverified';
            final fullName =
                (row['display_name'] as String?)?.trim().isNotEmpty == true
                ? (row['display_name'] as String).trim()
                : (usersData?['full_name']?.toString() ?? 'Worker');
            final avatarUrl =
                (row['avatar_url'] as String?)?.trim().isNotEmpty == true
                ? (row['avatar_url'] as String).trim()
                : usersData?['avatar_url'];
            final wpId = row['worker_profile_id']?.toString() ?? '';
            rawWorkers.add({
              'worker_profile_id': row['worker_profile_id'],
              'user_id': row['user_id'],
              'full_name': fullName,
              'avatar_url': avatarUrl,
              'title': row['title'] ?? 'Worker',
              'location': row['location'] ?? row['working_area'] ?? 'Dhaka',
              'expected_rate':
                  (row['expected_rate'] as num?)?.toDouble() ?? 0.0,
              'verification_status': verificationStatus,
              'rating_average': effectiveRating,
              'total_reviews': totalReviews,
              'completed_jobs': (row['completed_jobs'] as num?)?.toInt() ?? 0,
              'years_experience':
                  (row['years_experience'] as num?)?.toInt() ?? 0,
              'is_verified': verificationStatus.toLowerCase() == 'verified',
              'skills': workerSkillsMap[wpId] ?? const <String>[],
            });
          }
        }
      }

      // If no workers are registered in this category/zone, do NOT fabricate data
      if (rawWorkers.isNotEmpty) {
        // Run algorithmic matching engine on real workers
        _matches = MatchingScoringEngine.rankCandidates(
          requirementId: requirementId,
          requirementZone: requirementZone,
          clientBudget: clientBudget,
          rawWorkers: rawWorkers,
          requiredSkills: resolvedRequiredSkills.toList(),
        );

        // Persist match audit log to Supabase
        if (client != null && _matches.isNotEmpty) {
          _persistMatchesSilently(
            client,
            requirementId,
            _matches.take(5).toList(),
          );
        }
      } else {
        _matches = [];
      }
    } catch (e) {
      _errorMessage = 'Error retrieving matching specialists: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void _persistMatchesSilently(
    SupabaseClient client,
    String reqId,
    List<MatchResultEntity> topMatches,
  ) async {
    if (!UuidUtil.isValidUuid(reqId)) return;
    try {
      final records = topMatches
          .map(
            (m) => {
              'worker_profile_id': m.workerProfileId,
              'match_score': m.matchScore,
              'rank_position': m.rankPosition,
              'skill_score': m.skillScore,
              'distance_score': m.distanceScore,
              'rating_score': m.ratingScore,
              'rate_score': m.rateScore,
              'experience_score': m.experienceScore,
            },
          )
          .toList();
      await client.rpc(
        'save_requirement_matches',
        params: {'p_requirement_id': reqId, 'p_matches': records},
      );
    } catch (_) {
      // Best-effort audit logging
    }
  }
}
