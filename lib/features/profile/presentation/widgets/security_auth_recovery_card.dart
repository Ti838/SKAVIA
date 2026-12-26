import 'package:flutter/material.dart';

import '../../../../core/extensions/context_extensions.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../core/localization/bilingual_text.dart';

/// Password reset trigger and MFA notices card.
class SecurityAuthRecoveryCard extends StatelessWidget {
  final bool isSendingReset;
  final VoidCallback onSendPasswordReset;
  final VoidCallback? onChangePassword;

  const SecurityAuthRecoveryCard({
    super.key,
    required this.isSendingReset,
    required this.onSendPasswordReset,
    this.onChangePassword,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final tokens = context.skavia;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          context.pick(
            'Account Authentication & Recovery',
            'অ্যাকাউন্টের নিরাপত্তা ও পুনরুদ্ধার',
          ),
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
              if (onChangePassword != null) ...[
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: tokens.softBlueBg,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.password_rounded,
                      color: tokens.brandAccent,
                    ),
                  ),
                  title: Text(
                    context.pick('Change password', 'পাসওয়ার্ড বদলান'),
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: colorScheme.onSurface,
                    ),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: onChangePassword,
                ),
                Divider(color: tokens.subtleBorder, height: 12),
              ],
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: tokens.softBlueBg,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.lock_reset_rounded,
                    color: tokens.brandAccent,
                  ),
                ),
                title: Text(
                  context.pick(
                    'Reset Account Password',
                    'পাসওয়ার্ড রিসেট করুন',
                  ),
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: colorScheme.onSurface,
                  ),
                ),
                subtitle: Text(
                  context.pick(
                    'Get a reset link by email if you forgot it',
                    'ইমেইলে পাসওয়ার্ড রিসেট লিংক পাঠান',
                  ),
                  style: TextStyle(
                    fontSize: 12,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                trailing: isSendingReset
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.chevron_right_rounded),
                onTap: isSendingReset ? null : onSendPasswordReset,
              ),
              Divider(color: tokens.subtleBorder, height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.verified_user_outlined,
                    size: 18,
                    color: tokens.mutedText,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      context.pick(
                        'SMS Phone OTP & Job PIN Verification protect bookings. Hardware/TOTP MFA is managed through Firebase Phone/Google sign-in.',
                        'ফোনের এসএমএস কোড ও কাজ শেষের কোড আপনার বুকিং সুরক্ষিত রাখে। দুই ধাপের যাচাই ফোন/Google সাইন ইনের মাধ্যমে পরিচালিত হয়।',
                      ),
                      style: TextStyle(
                        fontSize: 11.5,
                        color: colorScheme.onSurfaceVariant,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
