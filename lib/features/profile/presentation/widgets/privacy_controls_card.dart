import 'package:flutter/material.dart';

import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/services/presence_service.dart';
import '../../../../shared/widgets/app_card.dart';
import '../controllers/profile_controller.dart';
import '../../../navigation/presentation/widgets/legal_policies_sheet.dart';
import '../../../../core/localization/bilingual_text.dart';

/// Privacy controls card for Profile directory visibility and phone sharing consent.
class PrivacyControlsCard extends StatelessWidget {
  final ProfileController controller;
  final Map<String, dynamic> privacy;

  const PrivacyControlsCard({
    super.key,
    required this.controller,
    required this.privacy,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final tokens = context.skavia;
    final sharePhone =
        privacy['share_phone_with_assigned_specialist'] as bool? ?? true;
    final dataConsent = privacy['data_sharing_consent'] as bool? ?? true;
    final visibility = privacy['profile_visibility']?.toString() ?? 'public';
    final showOnlineStatus =
        privacy['show_online_status'] as bool? ??
        PresenceService.instance.showOnlineStatus;
    final showLastSeen =
        privacy['show_last_seen'] as bool? ??
        PresenceService.instance.showLastSeen;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          context.pick('Privacy Controls', 'গোপনীয়তার নিয়ন্ত্রণ'),
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: colorScheme.onSurface,
          ),
        ),
        const SizedBox(height: 10),
        AppCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.pick(
                  'Profile Directory Visibility',
                  'প্রোফাইল কারা দেখতে পারবে',
                ),
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children:
                    [
                      ('public', context.pick('Public', 'সবাই')),
                      (
                        'verified_only',
                        context.pick('Verified Users', 'যাচাইকৃত ব্যবহারকারী'),
                      ),
                      ('private', context.pick('Private', 'শুধু আমি')),
                    ].map((entry) {
                      final active = visibility == entry.$1;
                      return InkWell(
                        onTap: () {
                          final next = Map<String, dynamic>.from(privacy);
                          next['profile_visibility'] = entry.$1;
                          controller.updatePrivacySettings(next);
                        },
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: active
                                ? tokens.brandAccent.withValues(alpha: 0.16)
                                : colorScheme.surfaceContainerHighest
                                      .withValues(alpha: 0.5),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: active
                                  ? tokens.brandAccent
                                  : tokens.subtleBorder,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (active) ...[
                                Icon(
                                  Icons.check_rounded,
                                  size: 14,
                                  color: tokens.brandAccent,
                                ),
                                const SizedBox(width: 6),
                              ],
                              Flexible(
                                child: Text(
                                  entry.$2,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: active
                                        ? FontWeight.w800
                                        : FontWeight.w600,
                                    color: active
                                        ? tokens.brandAccent
                                        : colorScheme.onSurface,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
              ),
              Divider(color: tokens.subtleBorder, height: 22),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  context.pick(
                    'Share Phone with Assigned Specialist',
                    'নির্ধারিত বিশেষজ্ঞকে ফোন নম্বর দেখান',
                  ),
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: colorScheme.onSurface,
                  ),
                ),
                subtitle: Text(
                  context.pick(
                    'Allows your technician to call upon dispatch confirmation',
                    'কাজ নিশ্চিত হলে টেকনিশিয়ান আপনাকে কল করতে পারবেন',
                  ),
                  style: TextStyle(
                    fontSize: 12,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                value: sharePhone,
                activeThumbColor: tokens.brandAccent,
                onChanged: (val) {
                  final next = Map<String, dynamic>.from(privacy);
                  next['share_phone_with_assigned_specialist'] = val;
                  controller.updatePrivacySettings(next);
                },
              ),
              Divider(color: tokens.subtleBorder, height: 12),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  context.pick(
                    'Service Quality & Analytics Consent',
                    'সার্ভিসের মান ও বিশ্লেষণে সম্মতি',
                  ),
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: colorScheme.onSurface,
                  ),
                ),
                subtitle: Text(
                  context.pick(
                    'Helps SKAVIA improve branch dispatch matching accuracy',
                    'আরও ভালো বিশেষজ্ঞ মেলাতে SKAVIA-কে সাহায্য করে',
                  ),
                  style: TextStyle(
                    fontSize: 12,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                value: dataConsent,
                activeThumbColor: tokens.brandAccent,
                onChanged: (val) {
                  final next = Map<String, dynamic>.from(privacy);
                  next['data_sharing_consent'] = val;
                  controller.updatePrivacySettings(next);
                },
              ),
              Divider(color: tokens.subtleBorder, height: 12),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  context.pick('Show Online Status', 'অনলাইন আছি কি না দেখান'),
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: colorScheme.onSurface,
                  ),
                ),
                subtitle: Text(
                  context.pick(
                    'Allow clients and team members to see when you are active',
                    'আপনি কখন সক্রিয় তা গ্রাহক ও টিমের সদস্যরা দেখতে পারবেন',
                  ),
                  style: TextStyle(
                    fontSize: 11.5,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                value: showOnlineStatus,
                activeThumbColor: tokens.brandAccent,
                onChanged: (val) {
                  final next = Map<String, dynamic>.from(privacy);
                  next['show_online_status'] = val;
                  controller.updatePrivacySettings(next);
                  PresenceService.instance.setPrivacyPreferences(
                    showOnlineStatus: val,
                  );
                },
              ),
              Divider(color: tokens.subtleBorder, height: 12),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  context.pick(
                    'Show Last Seen Timestamp',
                    'শেষ কখন ছিলাম তা দেখান',
                  ),
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: colorScheme.onSurface,
                  ),
                ),
                subtitle: Text(
                  context.pick(
                    'Display your last active time when offline',
                    'অফলাইনে থাকলে শেষ সক্রিয় থাকার সময় দেখাবে',
                  ),
                  style: TextStyle(
                    fontSize: 11.5,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                value: showLastSeen,
                activeThumbColor: tokens.brandAccent,
                onChanged: (val) {
                  final next = Map<String, dynamic>.from(privacy);
                  next['show_last_seen'] = val;
                  controller.updatePrivacySettings(next);
                  PresenceService.instance.setPrivacyPreferences(
                    showLastSeen: val,
                  );
                },
              ),
              Divider(color: tokens.subtleBorder, height: 12),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  Icons.gavel_rounded,
                  size: 20,
                  color: tokens.brandAccent,
                ),
                title: Text(
                  context.pick(
                    'Privacy Policy & Terms of Service',
                    'গোপনীয়তা নীতি ও সেবার শর্তাবলি',
                  ),
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: colorScheme.onSurface,
                  ),
                ),
                subtitle: Text(
                  context.pick(
                    'Review NID data rights, 15% fee schedule & escrow rules',
                    'এনআইডি তথ্যের অধিকার, ১৫% ফি ও এসক্রোর নিয়ম দেখুন',
                  ),
                  style: TextStyle(
                    fontSize: 11.5,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                trailing: Icon(
                  Icons.chevron_right_rounded,
                  color: colorScheme.onSurfaceVariant,
                ),
                onTap: () => LegalPoliciesSheet.show(context),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
