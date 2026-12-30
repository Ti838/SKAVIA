import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../app/config/app_config.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/services/app_language_service.dart';
import '../../../../core/storage/local_cache_service.dart';
import '../../../../core/utils/supabase_guard.dart';
import '../../data/datasources/live_job_feed_datasource.dart';
import '../../data/models/requirement_model.dart';
import 'feed_card_actions.dart';
import 'feed_card_body.dart';
import 'feed_card_header.dart';
import 'post_comments_sheet.dart';
import '../../../../core/localization/bilingual_text.dart';

export 'feed_card_actions.dart';
export 'feed_card_body.dart';
export 'feed_card_header.dart';

/// Social Marketplace Feed Card
/// Aligned with SKAVIA SRS Section 3.1 & Production Master Prompt.
/// Coordinates author header, post body, interaction actions,
/// saving, link sharing, and direct bidding/messaging.
class JobRequirementFeedCard extends StatefulWidget {
  final JobRequirementItem job;
  final VoidCallback? onApply;
  final VoidCallback? onMessage;
  final ValueChanged<JobRequirementItem>? onJobUpdated;

  const JobRequirementFeedCard({
    super.key,
    required this.job,
    this.onApply,
    this.onMessage,
    this.onJobUpdated,
  });

  @override
  State<JobRequirementFeedCard> createState() => _JobRequirementFeedCardState();
}

class _JobRequirementFeedCardState extends State<JobRequirementFeedCard> {
  // Kept per account, under the same keys the feed reads.
  String get _likedCacheKey => _accountKey('liked');
  String get _savedCacheKey => _accountKey('saved');

  static String _accountKey(String kind) {
    final uid = currentAppUserId();
    return uid == null || uid.isEmpty
        ? 'skavia_feed_${kind}_ids'
        : 'skavia_feed_${kind}_${uid}_ids';
  }

  late bool _isLiked;
  late int _likesCount;
  late bool _isSaved;
  late int _commentsCount;

  @override
  void initState() {
    super.initState();
    _syncFromPropsAndCache();
  }

  @override
  void didUpdateWidget(covariant JobRequirementFeedCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.job != widget.job) {
      _syncFromPropsAndCache();
    }
  }

  Set<String> _readIdSet(String key) {
    final raw = LocalCacheService.instance.get(key);
    if (raw is List) {
      return raw.map((e) => e.toString()).toSet();
    }
    return <String>{};
  }

  void _writeIdToggle(String key, String id, bool enabled) {
    final ids = _readIdSet(key);
    if (enabled) {
      ids.add(id);
    } else {
      ids.remove(id);
    }
    LocalCacheService.instance.put(key, ids.toList());
  }

  void _syncFromPropsAndCache() {
    final likedIds = _readIdSet(_likedCacheKey);
    final savedIds = _readIdSet(_savedCacheKey);
    _isLiked = widget.job.isLikedByMe || likedIds.contains(widget.job.id);
    _likesCount = widget.job.likesCount;
    if (_isLiked && !widget.job.isLikedByMe && _likesCount == 0) {
      _likesCount = 1;
    }
    _isSaved = widget.job.isSavedByMe || savedIds.contains(widget.job.id);
    _commentsCount = widget.job.commentsCount;
  }

  Future<void> _toggleLike() async {
    String? uid;
    try {
      uid = FirebaseAuth.instance.currentUser?.uid;
    } catch (_) {}
    if (uid == null || uid.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            pickText(
              'Please sign in to like posts.',
              'পোস্টে লাইক দিতে সাইন ইন করুন।',
            ),
          ),
        ),
      );
      return;
    }

    final prevLiked = _isLiked;
    final prevCount = _likesCount;
    final nextLiked = !prevLiked;
    final nextCount = (prevCount + (nextLiked ? 1 : -1)).clamp(0, 1 << 30);

    setState(() {
      _isLiked = nextLiked;
      _likesCount = nextCount;
    });

    try {
      await LiveJobFeedDataSource().togglePostLike(
        requirementId: widget.job.id,
        userId: uid,
        isLiked: nextLiked,
      );
      widget.onJobUpdated?.call(
        widget.job.copyWith(isLikedByMe: nextLiked, likesCount: nextCount),
      );
    } catch (_) {
      if (mounted) {
        setState(() {
          _isLiked = prevLiked;
          _likesCount = prevCount;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              pickText(
                'Could not update like. Check your connection.',
                'লাইক আপডেট করা যায়নি। সংযোগ দেখে নিন।',
              ),
            ),
          ),
        );
      }
    }
  }

  void _toggleSave() {
    setState(() {
      _isSaved = !_isSaved;
    });

    _writeIdToggle(_savedCacheKey, widget.job.id, _isSaved);

    final updated = widget.job.copyWith(isSavedByMe: _isSaved);
    widget.onJobUpdated?.call(updated);

    final isBn = AppLanguageService.isBengali;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          _isSaved
              ? (isBn ? 'সংরক্ষিত তালিকায় যোগ করা হয়েছে' : 'Saved to bookmarks')
              : (isBn
                    ? 'সংরক্ষিত তালিকা থেকে সরানো হয়েছে'
                    : 'Removed from bookmarks'),
        ),
        duration: const Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _sharePost() {
    final link =
        '${AppConfig.releaseApiBaseUrl.replaceAll(RegExp(r'/+$'), '')}/download?req=${widget.job.id}';
    Clipboard.setData(ClipboardData(text: link));
    final isBn = AppLanguageService.isBengali;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          isBn
              ? 'পোস্টের লিংক কপি করা হয়েছে: $link'
              : 'Post link copied to clipboard: $link',
        ),
        duration: const Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _openComments() {
    PostCommentsSheet.show(
      context,
      job: widget.job,
      onCommentAdded: () {
        setState(() {
          _commentsCount++;
        });
        final updated = widget.job.copyWith(commentsCount: _commentsCount);
        widget.onJobUpdated?.call(updated);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isEmergency = widget.job.urgency.toLowerCase().contains('emergency');
    final colorScheme = context.colorScheme;
    final tokens = context.skavia;
    final isDark = context.isDarkMode;

    return Container(
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isEmergency
              ? AppColors.accentCoral.withValues(alpha: 0.45)
              : tokens.border,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Author Header Row
          FeedCardHeader(job: widget.job),

          // 2. Title, Description, Location & Budget Body
          FeedCardBody(job: widget.job),

          const SizedBox(height: 12),
          Divider(height: 1, color: tokens.border),

          // 3. Social Interactions & Bid/Apply Actions
          FeedCardActions(
            isLiked: _isLiked,
            likesCount: _likesCount,
            commentsCount: _commentsCount,
            isSaved: _isSaved,
            onLike: _toggleLike,
            onComment: _openComments,
            onShare: _sharePost,
            onSave: _toggleSave,
            onApply: widget.onApply,
          ),
        ],
      ),
    );
  }
}
