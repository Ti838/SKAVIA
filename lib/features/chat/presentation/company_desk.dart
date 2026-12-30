import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app/router/app_routes.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/localization/bilingual_text.dart';
import '../../../core/utils/supabase_guard.dart';
import '../../../core/utils/ui_feedback_helper.dart';
import '../data/datasources/chat_remote_datasource.dart';

/// Opens the in-app chat with SKAVIA. Someone who is not signed in cannot own a
/// conversation, so they are sent to the contact form on the website.
Future<void> openCompanyDesk(BuildContext context) async {
  final client = tryGetSupabaseClient();
  if ((currentAppUserId() ?? '').isEmpty || client == null) {
    final uri = Uri.parse(AppConstants.supportContactUrl);
    var opened = false;
    try {
      opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
    if (!opened && context.mounted) {
      UiFeedbackHelper.showInfo(
        context,
        pickText(
          'Contact SKAVIA: ${AppConstants.supportContactUrl}',
          'SKAVIA-র সাথে যোগাযোগ: ${AppConstants.supportContactUrl}',
        ),
      );
    }
    return;
  }

  final failed = pickText(
    'Could not open the SKAVIA chat. Please try again.',
    'SKAVIA চ্যাট খোলা যায়নি। আবার চেষ্টা করুন।',
  );
  try {
    final res = await client.rpc('open_company_desk_conversation');
    if (!context.mounted) return;
    final conversationId = res is Map && res['success'] == true
        ? res['conversation_id']?.toString() ?? ''
        : '';
    if (conversationId.isEmpty) {
      final reason = res is Map ? res['error']?.toString() ?? '' : '';
      UiFeedbackHelper.showError(context, reason.isEmpty ? failed : reason);
      return;
    }
    await Navigator.pushNamed(
      context,
      AppRoutes.chatRoom,
      arguments: {
        'conversationId': conversationId,
        'otherParticipantName': companyDeskName(),
        'otherParticipantAvatar': '',
        'otherParticipantId': res['company_user_id']?.toString() ?? '',
        'isCompanyDesk': true,
      },
    );
  } catch (_) {
    if (context.mounted) UiFeedbackHelper.showError(context, failed);
  }
}
