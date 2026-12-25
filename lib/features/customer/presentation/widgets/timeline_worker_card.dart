import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../app/theme/app_dimensions.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/utils/uuid_util.dart';
import '../../../chat/presentation/screens/chat_room_screen.dart';
import '../../../../core/localization/bilingual_text.dart';

/// Card showing assigned worker info, phone dialer action, and direct chat action.
class TimelineWorkerCard extends StatelessWidget {
  final String workerName;
  final String tradeTitle;
  final String requestId;
  final String? workerPhone;
  final String? workerUserId;
  final String? conversationId;

  const TimelineWorkerCard({
    super.key,
    required this.workerName,
    required this.tradeTitle,
    required this.requestId,
    this.workerPhone,
    this.workerUserId,
    this.conversationId,
  });

  Future<void> _callWorker(BuildContext context) async {
    final rawPhone = workerPhone?.trim() ?? '';
    final phone = rawPhone.isNotEmpty
        ? rawPhone
        : AppConstants.supportHelpline.trim();
    if (phone.isEmpty) {
      final mailUri = Uri(
        scheme: 'mailto',
        path: AppConstants.supportEmail,
        queryParameters: {'subject': 'Booking Help ($requestId)'},
      );
      if (await canLaunchUrl(mailUri)) {
        await launchUrl(mailUri);
      } else if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              pickText(
                'Specialist phone unavailable. Contact ${AppConstants.supportEmail}.',
                'বিশেষজ্ঞের ফোন নম্বর নেই। ${AppConstants.supportEmail} ঠিকানায় যোগাযোগ করুন।',
              ),
            ),
          ),
        );
      }
      return;
    }
    final uri = Uri(scheme: 'tel', path: phone);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    } else if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            rawPhone.isNotEmpty
                ? pickText(
                    'Dialer unavailable. Dial $phone directly.',
                    'ফোন অ্যাপ খোলা যায়নি। সরাসরি $phone নম্বরে কল করুন।',
                  )
                : pickText(
                    'Specialist phone not on file. Calling SKAVIA Support: $phone',
                    'বিশেষজ্ঞের ফোন নম্বর দেওয়া নেই। SKAVIA সাপোর্টে কল করা হচ্ছে: $phone',
                  ),
          ),
        ),
      );
    }
  }

  void _openChat(BuildContext context) {
    final convId = conversationId?.trim() ?? '';
    final otherUid = workerUserId?.trim() ?? '';
    final currentUid = FirebaseAuth.instance.currentUser?.uid ?? '';
    if ((UuidUtil.isValidUuid(convId) || otherUid.isNotEmpty) &&
        currentUid.isNotEmpty &&
        otherUid != currentUid) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ChatRoomScreen(
            conversationId: convId,
            otherParticipantName: workerName,
            otherParticipantId: otherUid,
            serviceRequestId: requestId,
          ),
        ),
      );
      return;
    }
    Navigator.of(context).pushNamed(AppRoutes.chatList);
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final tokens = context.skavia;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);

    return Container(
      padding: const EdgeInsets.all(AppDimensions.paddingMedium),
      decoration: BoxDecoration(
        color: tokens.cardBg,
        borderRadius: BorderRadius.circular(AppDimensions.radiusLarge),
        border: Border.all(color: tokens.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final stackActions = constraints.maxWidth < 290 || textScale > 1.35;

          final infoRow = Row(
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: tokens.softBlueBg,
                child: Icon(Icons.person, color: tokens.brandAccent, size: 28),
              ),
              const SizedBox(width: AppDimensions.paddingMedium),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      workerName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.titleMedium.copyWith(
                        fontWeight: FontWeight.w800,
                        color: colorScheme.onSurface,
                      ),
                    ),
                    Text(
                      tradeTitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodySmall.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              if (!stackActions) ...[
                IconButton(
                  icon: Icon(
                    Icons.phone_in_talk_rounded,
                    color: tokens.brandAccent,
                  ),
                  tooltip: context.pick(
                    'Call Specialist',
                    'বিশেষজ্ঞকে কল করুন',
                  ),
                  onPressed: () => _callWorker(context),
                ),
                IconButton(
                  icon: Icon(
                    Icons.chat_bubble_outline_rounded,
                    color: tokens.brandAccent,
                  ),
                  tooltip: context.pick(
                    'Chat with Specialist',
                    'বিশেষজ্ঞের সঙ্গে চ্যাট করুন',
                  ),
                  onPressed: () => _openChat(context),
                ),
              ],
            ],
          );

          if (!stackActions) return infoRow;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              infoRow,
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => _callWorker(context),
                    icon: Icon(
                      Icons.phone_in_talk_rounded,
                      size: 16,
                      color: tokens.brandAccent,
                    ),
                    label: Text(
                      context.pick('Call', 'কল'),
                      style: TextStyle(color: tokens.brandAccent),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: tokens.brandAccent),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _openChat(context),
                    icon: Icon(
                      Icons.chat_bubble_outline_rounded,
                      size: 16,
                      color: tokens.brandAccent,
                    ),
                    label: Text(
                      context.pick('Chat', 'চ্যাট'),
                      style: TextStyle(color: tokens.brandAccent),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: tokens.brandAccent),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}
