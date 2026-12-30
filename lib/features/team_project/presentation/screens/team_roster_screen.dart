import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimensions.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/utils/supabase_guard.dart';
import '../../../../core/utils/ui_feedback_helper.dart';
import '../../../../core/utils/uuid_util.dart';
import '../../../../core/constants/database_tables.dart';
import '../../../../shared/widgets/app_app_bar.dart';
import '../../../../shared/widgets/user_avatar.dart';
import '../../../chat/data/datasources/chat_remote_datasource.dart';
import '../../../chat/presentation/screens/chat_room_screen.dart';
import '../../data/datasources/project_remote_datasource.dart';
import '../../domain/entities/project_permissions.dart';
import '../../../../core/utils/user_error_text.dart';
import '../../../../core/localization/bilingual_text.dart';

/// Screen listing team members, their roles, certifications, and project workload.
/// Loads live data from Supabase with zero fake profiles.
class TeamRosterScreen extends StatefulWidget {
  final String projectId;
  final String projectTitle;

  const TeamRosterScreen({
    super.key,
    required this.projectId,
    this.projectTitle = 'Turnkey Project Team',
  });

  @override
  State<TeamRosterScreen> createState() => _TeamRosterScreenState();
}

class _TeamRosterScreenState extends State<TeamRosterScreen> {
  bool _isLoading = true;
  List<Map<String, dynamic>> _members = [];
  ProjectPermissions _permissions = ProjectPermissions.none;

  @override
  void initState() {
    super.initState();
    _loadTeamMembers();
  }

  Future<void> _loadTeamMembers() async {
    final client = tryGetSupabaseClient();
    if (client == null || !UuidUtil.isValidUuid(widget.projectId)) {
      if (mounted) setState(() => _isLoading = false);
      return;
    }

    try {
      final permissions = await ProjectRemoteDataSource().fetchPermissions(
        widget.projectId,
        currentAppUserId(),
      );
      if (mounted) setState(() => _permissions = permissions);

      final res = await client
          .from(DatabaseTables.teamMembers)
          .select(
            'team_member_id, role_in_team, is_team_leader, allocation_type, allocation_value, '
            'teams!inner(project_id), '
            'worker_profiles(user_id, title, rating_average, total_reviews, completed_jobs, verification_status, users(full_name, avatar_url))',
          )
          .eq('teams.project_id', widget.projectId)
          .limit(25);

      final taskCountByMember = <String, int>{};
      try {
        final taskRows = await client
            .from('tasks')
            .select('assigned_team_member_id, status')
            .eq('project_id', widget.projectId);
        for (final t in (taskRows as List)) {
          final tmId = t['assigned_team_member_id']?.toString() ?? '';
          final st = t['status']?.toString() ?? '';
          if (tmId.isNotEmpty && st != 'Verified' && st != 'Completed') {
            taskCountByMember[tmId] = (taskCountByMember[tmId] ?? 0) + 1;
          }
        }
      } catch (_) {}

      if (mounted) {
        setState(() {
          _members = (res as List).map((m) {
            final tmId = m['team_member_id']?.toString() ?? '';
            final worker = m['worker_profiles'] as Map<String, dynamic>?;
            final user = worker?['users'] as Map<String, dynamic>?;
            final name =
                (user?['full_name'] as String?)?.trim() ??
                pickText('Specialist', 'বিশেষজ্ঞ');
            final role =
                (m['role_in_team'] as String?)?.trim() ??
                pickText('Team Member', 'টিমের সদস্য');
            final trade =
                (worker?['title'] as String?)?.trim() ??
                pickText('Trade Specialist', 'বিশেষজ্ঞ');
            final reviews = (worker?['total_reviews'] as num?)?.toInt() ?? 0;
            final rawRating =
                (worker?['rating_average'] as num?)?.toDouble() ?? 0.0;
            final isVerified =
                (worker?['verification_status'] as String?)?.toLowerCase() ==
                'verified';

            return {
              'teamMemberId': tmId,
              'userId': worker?['user_id']?.toString() ?? '',
              'name': name,
              'role': role,
              'trade': trade,
              'activeTasks': taskCountByMember[tmId] ?? 0,
              'isVerified': isVerified,
              'isLeader': m['is_team_leader'] == true,
              'rating': reviews > 0 ? rawRating : 0.0,
            };
          }).toList();
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _openInviteSpecialistSheet() async {
    if (!UuidUtil.isValidUuid(widget.projectId)) {
      UiFeedbackHelper.showInfo(
        context,
        pickText(
          'Open a live project workspace first to invite verified specialists.',
          'যাচাইকৃত বিশেষজ্ঞকে আমন্ত্রণ জানাতে আগে একটি চালু প্রজেক্ট খুলুন।',
        ),
      );
      return;
    }
    final client = tryGetSupabaseClient();
    if (client == null) return;
    final List<Map<String, dynamic>> candidates;
    try {
      final rows = await client
          .from('marketplace_public_profiles')
          .select('worker_profile_id, title, full_name, verification_status')
          .eq('is_available', true)
          // Descending puts 'Verified' ahead of the other statuses.
          .order('verification_status', ascending: false)
          .limit(20);
      candidates = List<Map<String, dynamic>>.from(rows as List);
    } catch (e) {
      if (mounted) UiFeedbackHelper.showError(context, userErrorText(e));
      return;
    }
    if (!mounted) return;
    candidates.sort(
      (a, b) =>
          (b['verification_status'] == 'Verified' ? 1 : 0) -
          (a['verification_status'] == 'Verified' ? 1 : 0),
    );

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(ctx).size.height * 0.65,
        ),
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              pickText('Add Specialist to Team', 'টিমে বিশেষজ্ঞ যোগ করুন'),
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            if (candidates.isEmpty)
              Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(
                  child: Text(
                    pickText(
                      'No available specialists found yet.',
                      'এখনও কোনো বিশেষজ্ঞ পাওয়া যায়নি।',
                    ),
                  ),
                ),
              )
            else
              Expanded(
                child: ListView.separated(
                  itemCount: candidates.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (ctx, i) {
                    final c = candidates[i];
                    final wpId = c['worker_profile_id']?.toString() ?? '';
                    final name = c['full_name']?.toString() ?? 'Specialist';
                    final trade = c['title']?.toString() ?? 'Trade Specialist';
                    final verified = c['verification_status'] == 'Verified';
                    return ListTile(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      title: Text(name),
                      subtitle: Text(
                        '$trade • ${verified ? pickText('Verified', 'যাচাইকৃত') : pickText('Not verified', 'যাচাই হয়নি')}',
                      ),
                      trailing: FilledButton(
                        onPressed: () async {
                          final error = await ProjectRemoteDataSource()
                              .addTeamMemberToProject(
                                projectId: widget.projectId,
                                workerProfileId: wpId,
                                roleInTeam: trade,
                              );
                          if (ctx.mounted) Navigator.pop(ctx);
                          if (!mounted) return;
                          if (error != null) {
                            UiFeedbackHelper.showError(
                              context,
                              localizedText(error),
                            );
                            return;
                          }
                          UiFeedbackHelper.showSuccess(
                            context,
                            pickText(
                              '$name added to team roster.',
                              '$name টিমে যোগ হয়েছেন।',
                            ),
                          );
                          await _loadTeamMembers();
                        },
                        child: Text(pickText('Assign', 'যোগ করুন')),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _makeLeader(Map<String, dynamic> member) async {
    final res = await ProjectRemoteDataSource().setTeamLeader(
      projectId: widget.projectId,
      teamMemberId: member['teamMemberId']?.toString() ?? '',
    );
    if (!mounted) return;
    if (res['success'] == true) {
      UiFeedbackHelper.showSuccess(
        context,
        pickText(
          '${member['name']} is now the Team Leader.',
          '${member['name']} এখন টিম লিডার।',
        ),
      );
      await _loadTeamMembers();
    } else {
      UiFeedbackHelper.showError(
        context,
        localizedOrNull(res['error']) ??
            pickText(
              'Could not set the Team Leader.',
              'টিম লিডার ঠিক করা যায়নি।',
            ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.skavia;
    final colorScheme = context.colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppAppBar(
        title: context.pick('Team Roster', 'টিমের তালিকা'),
        actions: [
          if (_permissions.canAddMember)
            IconButton(
              icon: Icon(
                Icons.person_add_alt_1_rounded,
                size: 22,
                color: colorScheme.onSurface,
              ),
              tooltip: context.pick('Assign Specialist', 'বিশেষজ্ঞ যোগ করুন'),
              onPressed: _openInviteSpecialistSheet,
            ),
        ],
      ),
      body: _isLoading
          ? Center(child: CircularProgressIndicator(color: tokens.brandAccent))
          : _members.isEmpty
          ? Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.people_outline_rounded,
                      size: 56,
                      color: tokens.mutedText,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      context.pick(
                        'No Specialists Assigned Yet',
                        'এখনও কোনো বিশেষজ্ঞ যোগ হয়নি',
                      ),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: AppTypography.headingFont,
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                        color: colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      context.pick(
                        'Specialists assigned to this project team by the Team Leader will appear here.',
                        'টিম লিডার এই প্রজেক্টে বিশেষজ্ঞ যোগ করলে এখানে দেখা যাবে।',
                      ),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        color: tokens.secondaryText,
                      ),
                    ),
                  ],
                ),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.all(AppDimensions.paddingLarge),
              itemCount: _members.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final member = _members[index];
                final rating = (member['rating'] as num?)?.toDouble() ?? 0.0;

                return Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: tokens.cardBg,
                    borderRadius: BorderRadius.circular(
                      AppDimensions.radiusLarge,
                    ),
                    border: Border.all(color: tokens.border),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(
                          alpha: isDark ? 0.16 : 0.03,
                        ),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      UserAvatar(
                        name: member['name'] as String,
                        isVerified: member['isVerified'] == true,
                        radius: 24,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  member['name'] as String,
                                  style: TextStyle(
                                    fontFamily: AppTypography.headingFont,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 15,
                                    color: colorScheme.onSurface,
                                  ),
                                ),
                                if (rating > 0)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: tokens.softPeachBg,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(
                                          Icons.star_rounded,
                                          size: 11,
                                          color: AppColors.accent,
                                        ),
                                        const SizedBox(width: 2),
                                        Text(
                                          rating.toStringAsFixed(1),
                                          style: const TextStyle(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.accent,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(
                              member['role'] as String,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: tokens.brandAccent,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              context.pick(
                                '${member['trade']} • ${member['activeTasks']} active tasks',
                                '${member['trade']} • ${member['activeTasks']}টি চলমান টাস্ক',
                              ),
                              style: TextStyle(
                                fontSize: 11.5,
                                color: tokens.mutedText,
                              ),
                            ),
                            if (member['isLeader'] == true)
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text(
                                  context.pick('Team Leader', 'টিম লিডার'),
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: tokens.brandAccent,
                                  ),
                                ),
                              )
                            else if (_permissions.canAssignLeader)
                              TextButton(
                                onPressed: () => _makeLeader(member),
                                child: Text(
                                  context.pick(
                                    'Make Team Leader',
                                    'টিম লিডার করুন',
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: Icon(
                          Icons.chat_bubble_outline_rounded,
                          color: tokens.brandAccent,
                          size: 20,
                        ),
                        onPressed: () async {
                          User? currentUser;
                          try {
                            currentUser = FirebaseAuth.instance.currentUser;
                          } catch (_) {
                            currentUser = null;
                          }
                          final otherUid = member['userId']?.toString() ?? '';
                          if (currentUser == null || otherUid.isEmpty) {
                            UiFeedbackHelper.showInfo(
                              context,
                              context.pick(
                                'Sign in to message ${member['name']}.',
                                '${member['name']}-কে বার্তা পাঠাতে সাইন ইন করুন।',
                              ),
                            );
                            return;
                          }
                          final conv = await ChatRemoteDataSource()
                              .getOrCreateConversation(
                                currentUserId: currentUser.uid,
                                otherUserId: otherUid,
                              );
                          if (!context.mounted) return;
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => ChatRoomScreen(
                                conversationId: conv.conversationId,
                                otherParticipantName: member['name'] as String,
                                otherParticipantId: otherUid,
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }
}
