import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/services/presence_service.dart';
import '../../../../core/utils/ui_feedback_helper.dart';
import '../../../../core/utils/user_error_text.dart';
import '../../../../core/utils/uuid_util.dart';
import '../../../../shared/widgets/app_app_bar.dart';
import '../../../../shared/widgets/presence_status_badge.dart';
import '../../../../shared/widgets/user_avatar.dart';
import '../../../chat/data/datasources/chat_remote_datasource.dart';
import '../../../customer/data/datasources/saved_workers_datasource.dart';
import '../../data/datasources/worker_profile_remote_datasource.dart';
import '../../../../core/localization/bilingual_text.dart';
import '../../../../core/utils/formatters.dart';

part 'worker_profile_detail_screen_data.dart';

/// Worker Profile Detail Screen displaying specialist credentials, stats, skills, and Message/Hire CTAs.
class WorkerProfileDetailScreen extends StatefulWidget {
  final String? workerProfileId;
  final String name;
  final String title;
  final double rating;
  final int reviewsCount;
  final String experience;
  final String location;
  final String hourlyRate;
  final List<String> skills;
  final String avatarUrl;
  final bool isVerified;

  const WorkerProfileDetailScreen({
    super.key,
    this.workerProfileId,
    this.name = 'Specialist',
    this.title = 'Trade Specialist',
    this.rating = 0.0,
    this.reviewsCount = 0,
    this.experience = '',
    this.location = 'Dhaka, Bangladesh',
    this.hourlyRate = 'Rate on Request',
    this.skills = const [],
    this.avatarUrl = '',
    this.isVerified = false,
  });

  @override
  State<WorkerProfileDetailScreen> createState() =>
      _WorkerProfileDetailScreenState();
}

/// What the parts of this screen share.
abstract class _WorkerProfileDetailScreenStateBase
    extends State<WorkerProfileDetailScreen> {
  final _profileRemote = WorkerProfileRemoteDataSource();

  late List<String> _displaySkills;

  List<Map<String, dynamic>> _portfolio = const [];

  List<Map<String, dynamic>> _certificates = const [];

  List<Map<String, dynamic>> _availabilitySlots = const [];

  String? _workerUserId;

  bool _loadingDetails = false;

  final _saved = const SavedWorkersDataSource();

  bool _isSaved = false;

  Stream<UserPresenceSnapshot?>? _presenceStream;

  String? _watchedUid;

  Widget _buildSectionHeader(BuildContext context, String title) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Text(
        title,
        style: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w700,
          color: context.colorScheme.onSurface,
        ),
      ),
    );
  }

  Widget _buildInfoRow(
    BuildContext context, {
    required IconData icon,
    required String label,
    required String value,
  }) {
    final tokens = context.skavia;
    final colorScheme = context.colorScheme;

    return Row(
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: tokens.subtleCardBg,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: tokens.border),
          ),
          child: Icon(icon, color: tokens.brandAccent, size: 20),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  color: tokens.mutedText,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: colorScheme.onSurface,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _WorkerProfileDetailScreenState
    extends _WorkerProfileDetailScreenStateBase
    with _WorkerProfileDetailScreenStateData {
  @override
  void initState() {
    super.initState();
    _displaySkills = List<String>.from(widget.skills);
    _loadPublicDetails();
    _loadSaved();
  }

  @override
  void dispose() {
    if (_watchedUid != null) {
      PresenceService.instance.unwatchUserPresence(_watchedUid!);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.skavia;
    final colorScheme = context.colorScheme;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppAppBar(
        title: context.pick('Worker Profile', 'কর্মী প্রোফাইল'),
        centerTitle: false,
        actions: [
          if (UuidUtil.isValidUuid(widget.workerProfileId ?? ''))
            IconButton(
              onPressed: _toggleSaved,
              tooltip: _isSaved
                  ? context.pick('Remove from saved', 'তালিকা থেকে সরান')
                  : context.pick('Save specialist', 'বিশেষজ্ঞকে সেভ করুন'),
              icon: Icon(
                _isSaved
                    ? Icons.bookmark_rounded
                    : Icons.bookmark_border_rounded,
              ),
            ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: tokens.border, width: 2),
                ),
                child: UserAvatar(
                  imageUrl: widget.avatarUrl,
                  name: widget.name,
                  radius: 42,
                  isVerified: widget.isVerified,
                ),
              ),
              const SizedBox(height: 14),

              // Name with optional Verified checkmark (only if genuinely verified)
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Flexible(
                    child: Text(
                      widget.name,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: AppTypography.headingFont,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: colorScheme.onSurface,
                      ),
                    ),
                  ),
                  if (widget.isVerified) ...[
                    const SizedBox(width: 6),
                    Icon(
                      Icons.verified_rounded,
                      color: tokens.tealAccent,
                      size: 18,
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 4),

              if (_presenceStream != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: StreamBuilder<UserPresenceSnapshot?>(
                    initialData: _watchedUid != null
                        ? PresenceService.instance.getCachedPresence(
                            _watchedUid!,
                          )
                        : null,
                    stream: _presenceStream,
                    builder: (context, snap) => PresenceStatusBadge(
                      snapshot: snap.data,
                      isBengali: context.isBengali,
                    ),
                  ),
                ),
              Text(
                widget.title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                  color: tokens.mutedText,
                ),
              ),
              const SizedBox(height: 6),

              if (widget.rating > 0)
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.star_rounded,
                      color: Color(0xFFF59E0B),
                      size: 18,
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        context.pick(
                          '${widget.rating} (${widget.reviewsCount} reviews)',
                          '${widget.rating} (${Formatters.toBengaliDigits(widget.reviewsCount)}টি রিভিউ)',
                        ),
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: colorScheme.onSurface,
                        ),
                      ),
                    ),
                  ],
                )
              else
                Text(
                  context.pick(
                    'New Specialist • No reviews yet',
                    'নতুন বিশেষজ্ঞ • এখনও রিভিউ নেই',
                  ),
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    color: tokens.mutedText,
                  ),
                ),
              const SizedBox(height: 22),

              // Action Buttons: Message & Hire
              LayoutBuilder(
                builder: (context, constraints) {
                  final stackVertically =
                      constraints.maxWidth < 290 || textScale > 1.3;

                  final messageButton = OutlinedButton(
                    onPressed: () async {
                      final currentUid = _safeCurrentUid();
                      if (currentUid.isEmpty) {
                        UiFeedbackHelper.showError(
                          context,
                          context.pick(
                            'Please sign in to message this specialist.',
                            'এই বিশেষজ্ঞকে বার্তা পাঠাতে সাইন ইন করুন।',
                          ),
                        );
                        return;
                      }
                      String? targetUserId = _workerUserId;
                      if ((targetUserId == null || targetUserId.isEmpty) &&
                          widget.workerProfileId != null &&
                          widget.workerProfileId!.isNotEmpty) {
                        targetUserId = await _profileRemote.resolveWorkerUserId(
                          widget.workerProfileId!,
                        );
                      }
                      if (targetUserId == null || targetUserId.isEmpty) {
                        if (context.mounted) {
                          UiFeedbackHelper.showError(
                            context,
                            context.pick(
                              'Unable to resolve specialist messaging account.',
                              'বিশেষজ্ঞের বার্তার অ্যাকাউন্ট পাওয়া যায়নি।',
                            ),
                          );
                        }
                        return;
                      }
                      try {
                        final conv = await ChatRemoteDataSource()
                            .getOrCreateConversation(
                              currentUserId: currentUid,
                              otherUserId: targetUserId,
                            );
                        if (context.mounted) {
                          Navigator.pushNamed(
                            context,
                            AppRoutes.chatRoom,
                            arguments: {
                              'conversationId': conv.conversationId,
                              'otherParticipantName': widget.name,
                              'otherParticipantAvatar': widget.avatarUrl,
                              'otherParticipantId': targetUserId,
                            },
                          );
                        }
                      } catch (e) {
                        if (context.mounted) {
                          UiFeedbackHelper.showError(
                            context,
                            context.pick(
                              'Unable to open chat with this specialist right now.',
                              'এখন এই বিশেষজ্ঞের সঙ্গে চ্যাট খোলা যাচ্ছে না।',
                            ),
                          );
                        }
                      }
                    },
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      side: BorderSide(color: tokens.border, width: 1.2),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(24),
                      ),
                    ),
                    child: Text(
                      context.pick('Message', 'বার্তা'),
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: colorScheme.onSurface,
                      ),
                    ),
                  );

                  final hireButton = ElevatedButton(
                    onPressed: () {
                      Navigator.pushNamed(
                        context,
                        AppRoutes.bookingConfirmation,
                        arguments: {
                          'workerProfileId':
                              widget.workerProfileId ??
                              'wp_${widget.name.replaceAll(' ', '_').toLowerCase()}',
                          'workerName': widget.name,
                          'tradeTitle': widget.title,
                          'hourlyRate': _parseHourlyRate(),
                          'jobTitle': '${widget.title} Service',
                          'location': widget.location,
                        },
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: tokens.brandAccent,
                      foregroundColor: tokens.onBrandAccent,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(24),
                      ),
                    ),
                    child: Text(
                      context.pick('Hire', 'নিয়োগ দিন'),
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  );

                  String? signedInUid;
                  try {
                    signedInUid = FirebaseAuth.instance.currentUser?.uid;
                  } catch (_) {}
                  final isOwnWorkerProfile =
                      signedInUid != null &&
                      signedInUid.isNotEmpty &&
                      _workerUserId != null &&
                      _workerUserId == signedInUid;
                  if (isOwnWorkerProfile) {
                    return SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () => Navigator.pushNamed(
                          context,
                          AppRoutes.workerProfile,
                          arguments: {'isEdit': true},
                        ),
                        icon: const Icon(Icons.edit_outlined, size: 18),
                        label: Text(
                          context.pick(
                            'This is your profile — Edit Specialist Profile',
                            'এটি আপনার প্রোফাইল — বিশেষজ্ঞ প্রোফাইল এডিট করুন',
                          ),
                          textAlign: TextAlign.center,
                        ),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            vertical: 13,
                            horizontal: 14,
                          ),
                          side: BorderSide(color: tokens.border, width: 1.2),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(24),
                          ),
                        ),
                      ),
                    );
                  }

                  if (stackVertically) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        messageButton,
                        const SizedBox(height: 10),
                        hireButton,
                      ],
                    );
                  }
                  return Row(
                    children: [
                      Expanded(child: messageButton),
                      const SizedBox(width: 12),
                      Expanded(child: hireButton),
                    ],
                  );
                },
              ),
              const SizedBox(height: 28),

              _buildInfoRow(
                context,
                icon: Icons.history_rounded,
                label: context.pick('Experience', 'অভিজ্ঞতা'),
                value: widget.experience,
              ),
              Divider(height: 24, color: tokens.subtleBorder),
              _buildInfoRow(
                context,
                icon: Icons.location_on_outlined,
                label: context.pick('Location', 'এলাকা'),
                value: widget.location,
              ),
              Divider(height: 24, color: tokens.subtleBorder),
              _buildInfoRow(
                context,
                icon: Icons.monetization_on_outlined,
                label: context.pick('Hourly Rate', 'ঘণ্টাপ্রতি রেট'),
                value: context.localized(widget.hourlyRate),
              ),
              const SizedBox(height: 28),

              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  context.pick('Skills', 'দক্ষতা'),
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: colorScheme.onSurface,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _displaySkills.map((skill) {
                    return Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: tokens.softBlueBg,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: tokens.brandAccent.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Text(
                        skill,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: tokens.brandAccent,
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
              if (_loadingDetails) ...[
                const SizedBox(height: 18),
                const Center(
                  child: SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
              ],
              if (_availabilitySlots.isNotEmpty) ...[
                const SizedBox(height: 24),
                _buildSectionHeader(
                  context,
                  context.pick('Availability', 'কখন পাওয়া যাবে'),
                ),
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _availabilitySlots.take(8).map((slot) {
                      final day = slot['day_of_week']?.toString() ?? '';
                      final start = (slot['start_time']?.toString() ?? '')
                          .split(':')
                          .take(2)
                          .join(':');
                      final end = (slot['end_time']?.toString() ?? '')
                          .split(':')
                          .take(2)
                          .join(':');
                      return Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: tokens.subtleCardBg,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: tokens.border),
                        ),
                        child: Text(
                          '$day $start–$end'.trim(),
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: colorScheme.onSurface,
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
              if (_certificates.isNotEmpty) ...[
                const SizedBox(height: 24),
                _buildSectionHeader(
                  context,
                  context.pick('Trade Certificates', 'কাজের সার্টিফিকেট'),
                ),
                const SizedBox(height: 10),
                ..._certificates.map((cert) {
                  final verified =
                      cert['verification_status']?.toString() == 'verified';
                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: tokens.subtleCardBg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: tokens.border),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          verified
                              ? Icons.verified_rounded
                              : Icons.workspace_premium_outlined,
                          size: 18,
                          color: verified ? tokens.success : tokens.brandAccent,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                cert['title']?.toString() ??
                                    context.pick('Certificate', 'সার্টিফিকেট'),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: colorScheme.onSurface,
                                ),
                              ),
                              if ((cert['issuer']?.toString() ?? '').isNotEmpty)
                                Text(
                                  cert['issuer']!.toString(),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: tokens.mutedText,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ],
              if (_portfolio.isNotEmpty) ...[
                const SizedBox(height: 24),
                _buildSectionHeader(
                  context,
                  context.pick('Portfolio Samples', 'কাজের নমুনা'),
                ),
                const SizedBox(height: 10),
                ..._portfolio.map((item) {
                  return Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: tokens.subtleCardBg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: tokens.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item['title']?.toString() ??
                              context.pick('Work Sample', 'কাজের নমুনা'),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: colorScheme.onSurface,
                          ),
                        ),
                        if ((item['description']?.toString() ?? '')
                            .isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            item['description']!.toString(),
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: tokens.secondaryText,
                            ),
                          ),
                        ],
                      ],
                    ),
                  );
                }),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
