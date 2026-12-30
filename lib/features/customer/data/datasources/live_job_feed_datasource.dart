import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/storage/local_cache_service.dart';
import '../../../../core/utils/category_resolver.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/supabase_guard.dart';
import '../../../../core/utils/uuid_util.dart';
import '../../../authentication/data/datasources/auth_remote_datasource.dart';
import '../../domain/requirement_post_rules.dart';
import '../../presentation/screens/live_job_feed_screen.dart';

class LiveJobFeedDataSource {
  static String _likedCacheKey(String? userId) =>
      userId != null && userId.isNotEmpty
      ? 'skavia_feed_liked_${userId}_ids'
      : 'skavia_feed_liked_ids';
  static String _savedCacheKey(String? userId) =>
      userId != null && userId.isNotEmpty
      ? 'skavia_feed_saved_${userId}_ids'
      : 'skavia_feed_saved_ids';
  static const String updatePrefix = RequirementPostRules.updatePrefix;

  final SupabaseClient? _supabase;

  LiveJobFeedDataSource({SupabaseClient? supabase})
    : _supabase = supabase ?? tryGetSupabaseClient();

  Set<String> _readCachedIdSet(String key) {
    final raw = LocalCacheService.instance.get(key);
    if (raw is List) {
      return raw.map((e) => e.toString()).toSet();
    }
    return <String>{};
  }

  /// Persists or deletes a like in `post_likes` with strict backend persistence.
  Future<void> togglePostLike({
    required String requirementId,
    required String? userId,
    required bool isLiked,
  }) async {
    final client = _supabase;
    if (client == null ||
        userId == null ||
        userId.isEmpty ||
        !UuidUtil.isValidUuid(requirementId)) {
      throw StateError('Sign in and reconnect to update post likes.');
    }

    if (isLiked) {
      await client
          .from('post_likes')
          .upsert(
            {'requirement_id': requirementId, 'user_id': userId},
            onConflict: 'requirement_id,user_id',
            ignoreDuplicates: true,
          );
    } else {
      await client
          .from('post_likes')
          .delete()
          .eq('requirement_id', requirementId)
          .eq('user_id', userId);
    }

    final cacheKey = _likedCacheKey(userId);
    final ids = _readCachedIdSet(cacheKey);
    if (isLiked) {
      ids.add(requirementId);
    } else {
      ids.remove(requirementId);
    }
    LocalCacheService.instance.put(cacheKey, ids.toList());
  }

  /// Fetches open marketplace posts from Supabase `requirements` with pagination.
  /// Throws on genuine backend/network failure so the UI displays a real ErrorView
  /// rather than silently disguising an error as an empty feed.
  Future<List<JobRequirementItem>> fetchOpenRequirements({
    int limit = 20,
    int offset = 0,
    String? currentUserId,
    bool savedOnly = false,
  }) async {
    final client = _supabase;
    if (client == null) {
      throw StateError('The live feed service is not configured.');
    }
    if (currentUserId == null || currentUserId.isEmpty) {
      throw StateError('Sign in to load the live service feed.');
    }

    // The feed's RLS policies require the Firebase custom `authenticated`
    // claim. On a cold launch, wait until the account-to-Postgres bridge has
    // restored that claim instead of racing the first request as `anon`.
    final claimsReady = await AuthRemoteDataSource().ensureSessionClaimsReady();
    if (!claimsReady) {
      throw StateError(
        'Your secure sign-in is still syncing. Please retry in a moment.',
      );
    }

    final savedIds = _readCachedIdSet(_savedCacheKey(currentUserId));
    if (savedOnly && savedIds.isEmpty) return const [];

    var query = client
        .from('requirements')
        .select(
          'requirement_id, title, description, location, budget, status, created_at, '
          'category_id, requirement_type, urgency, submitted_by, '
          'categories(name, slug), users!submitted_by(full_name)',
        )
        .eq('status', 'Open')
        // Filtered here, not after the fetch: paging relies on the list length.
        .neq('submitted_by', currentUserId);
    if (savedOnly) {
      query = query.inFilter('requirement_id', savedIds.toList());
    }
    final res = await query
        .order('created_at', ascending: false)
        .range(offset, offset + limit - 1);

    if (res.isEmpty) return const [];

    final reqIds = res
        .map((r) => r['requirement_id']?.toString() ?? '')
        .where(UuidUtil.isValidUuid)
        .toList();

    final likeCounts = <String, int>{};
    final remoteLikedByMe = <String>{};
    final commentCounts = <String, int>{};

    if (reqIds.isNotEmpty) {
      try {
        final likeRows = await client
            .from('post_likes')
            .select('requirement_id, user_id')
            .inFilter('requirement_id', reqIds);
        for (final lr in (likeRows as List)) {
          final rid = lr['requirement_id']?.toString() ?? '';
          if (rid.isEmpty) continue;
          likeCounts[rid] = (likeCounts[rid] ?? 0) + 1;
          if (lr['user_id']?.toString() == currentUserId) {
            remoteLikedByMe.add(rid);
          }
        }
      } catch (_) {}

      try {
        final commentRows = await client
            .from('post_comments')
            .select('requirement_id')
            .inFilter('requirement_id', reqIds);
        for (final cr in (commentRows as List)) {
          final rid = cr['requirement_id']?.toString() ?? '';
          if (rid.isNotEmpty) {
            commentCounts[rid] = (commentCounts[rid] ?? 0) + 1;
          }
        }
      } catch (_) {}
    }

    final List<JobRequirementItem> fetched = [];
    for (final row in res) {
      final id = row['requirement_id']?.toString() ?? '';
      final rawTitle = row['title']?.toString() ?? 'Service Requirement';
      final isMarkedUpdate = rawTitle.startsWith(updatePrefix);
      final title = isMarkedUpdate
          ? rawTitle.substring(updatePrefix.length).trim()
          : rawTitle;
      final parts = RequirementPostRules.splitDescription(
        row['description']?.toString() ?? '',
      );
      final mediaUrl = parts.mediaUrl;
      final desc = parts.text;
      final loc = row['location']?.toString() ?? '';
      final budget = (row['budget'] as num?)?.toDouble() ?? 0.0;
      final catId = row['category_id']?.toString() ?? '';
      final catObj = row['categories'] as Map<String, dynamic>?;
      final catName =
          catObj?['name']?.toString() ??
          (catId.isNotEmpty ? CategoryResolver.displayName(catId) : 'General');
      final authorObj = row['users'] as Map<String, dynamic>?;
      final parsedAuthor = authorObj?['full_name']?.toString().trim() ?? '';
      final clientName = parsedAuthor.isNotEmpty
          ? parsedAuthor
          : 'Client Member';
      final status = row['status']?.toString() ?? 'Open';
      final urgency = row['urgency']?.toString() ?? 'Medium';
      final reqType = (row['requirement_type']?.toString() ?? 'Simple')
          .toLowerCase();
      final postType = isMarkedUpdate
          ? 'Professional Update'
          : (reqType == 'complex' ? 'Service Request' : 'Job');

      final createdAt = row['created_at'] != null
          ? DateTime.tryParse(row['created_at'].toString())
          : null;
      final timeAgo = createdAt == null
          ? ''
          : Formatters.timeAgo(createdAt.toLocal());

      final isLiked = remoteLikedByMe.contains(id);
      final remoteCount = likeCounts[id] ?? 0;

      fetched.add(
        JobRequirementItem(
          id: id,
          title: title,
          category: catName,
          categoryId: catId,
          description: desc,
          location: loc,
          budgetMin: budget,
          budgetMax: budget,
          urgency: urgency,
          timeAgo: timeAgo,
          clientName: clientName,
          authorRole: 'Member',
          postType: postType,
          status: status,
          isLikedByMe: isLiked,
          likesCount: remoteCount,
          isSavedByMe: savedIds.contains(id),
          commentsCount: commentCounts[id] ?? 0,
          submittedBy: row['submitted_by']?.toString(),
          mediaUrl: mediaUrl,
        ),
      );
    }
    return fetched;
  }
}
