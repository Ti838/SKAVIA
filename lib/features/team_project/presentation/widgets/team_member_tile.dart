import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/utils/ui_feedback_helper.dart';
import '../../../../shared/widgets/user_avatar.dart';
import '../../../chat/data/datasources/chat_remote_datasource.dart';
import '../../../../core/localization/bilingual_text.dart';
import '../../../../core/utils/formatters.dart';

/// Reusable team member tile for Project Management board
class TeamMemberTile extends StatelessWidget {
  final Map<String, dynamic> member;
  final bool showChatButton;

  const TeamMemberTile({
    super.key,
    required this.member,
    this.showChatButton = false,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.skavia;
    final colorScheme = context.colorScheme;
    final name = member['name'] as String? ?? context.pick('Member', 'সদস্য');
    final role = member['role'] as String? ?? 'Developer';
    final isLeader = member['isLeader'] == true;
    final allocationType = member['allocationType']?.toString() ?? 'PERCENTAGE';
    final allocationValue =
        (member['allocationValue'] as num?)?.toDouble() ?? 0.0;
    final shareLabel = allocationValue > 0
        ? (allocationType == 'FIXED_AMOUNT'
              ? context.pick(
                  '৳${allocationValue.toStringAsFixed(0)} share',
                  '৳${Formatters.toBengaliDigits(allocationValue.toStringAsFixed(0))} অংশ',
                )
              : context.pick(
                  '${allocationValue.toStringAsFixed(allocationValue.truncateToDouble() == allocationValue ? 0 : 1)}% pool',
                  'টিমের অংশ ${Formatters.toBengaliDigits(allocationValue.toStringAsFixed(allocationValue.truncateToDouble() == allocationValue ? 0 : 1))}%',
                ))
        : null;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: tokens.cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: tokens.border),
      ),
      child: Row(
        children: [
          UserAvatar(name: name, radius: 20, isVerified: isLeader),
          const SizedBox(width: 12),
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
                      name,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: colorScheme.onSurface,
                      ),
                    ),
                    if (isLeader)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: tokens.softPeachBg,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          context.pick('Lead', 'লিডার'),
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFFD97706),
                          ),
                        ),
                      ),
                    if (shareLabel != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: tokens.softBlueBg,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          shareLabel,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: tokens.brandAccent,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  role,
                  style: TextStyle(fontSize: 12, color: tokens.mutedText),
                ),
              ],
            ),
          ),
          if (showChatButton)
            IconButton(
              icon: Icon(
                Icons.chat_bubble_outline_rounded,
                size: 20,
                color: tokens.brandAccent,
              ),
              onPressed: () async {
                String? currentUid;
                try {
                  currentUid = FirebaseAuth.instance.currentUser?.uid;
                } catch (_) {
                  currentUid = null;
                }
                if (currentUid == null) {
                  UiFeedbackHelper.showError(
                    context,
                    context.pick(
                      'Please sign in to chat with team members.',
                      'টিমের সদস্যদের সঙ্গে চ্যাট করতে সাইন ইন করুন।',
                    ),
                  );
                  return;
                }
                final otherId = member['userId']?.toString().trim() ?? '';
                if (otherId.isEmpty) {
                  UiFeedbackHelper.showInfo(
                    context,
                    context.pick(
                      'Messaging is available once the specialist joins with an active account.',
                      'বিশেষজ্ঞ সক্রিয় অ্যাকাউন্ট নিয়ে যোগ দিলে বার্তা পাঠানো যাবে।',
                    ),
                  );
                  return;
                }
                final conv = await ChatRemoteDataSource()
                    .getOrCreateConversation(
                      currentUserId: currentUid,
                      otherUserId: otherId,
                    );
                if (context.mounted) {
                  Navigator.pushNamed(
                    context,
                    AppRoutes.chatRoom,
                    arguments: {
                      'conversationId': conv.conversationId,
                      'otherParticipantName': name,
                      'otherParticipantId': otherId,
                    },
                  );
                }
              },
            )
          else if (isLeader)
            const Icon(
              Icons.workspace_premium_rounded,
              color: Color(0xFFF59E0B),
              size: 22,
            ),
        ],
      ),
    );
  }
}
