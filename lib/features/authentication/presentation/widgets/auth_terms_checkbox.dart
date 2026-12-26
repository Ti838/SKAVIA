import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';

import '../../../../core/extensions/context_extensions.dart';
import '../../../../shared/motion/sakuga_checkbox.dart';
import '../../../navigation/presentation/widgets/legal_policies_sheet.dart';

/// Terms of Service and Privacy Policy acceptance checkbox row with legal modals.
class AuthTermsCheckbox extends StatelessWidget {
  final bool value;
  final String? errorText;
  final ValueChanged<bool> onChanged;

  const AuthTermsCheckbox({
    super.key,
    required this.value,
    this.errorText,
    required this.onChanged,
  });

  void _openLegalPolicies(BuildContext context) {
    LegalPoliciesSheet.show(context);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final isBn = context.isBengali;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            SakugaCheckbox(
              value: value,
              semanticLabel: isBn
                  ? 'শর্তাবলী ও গোপনীয়তা নীতি গ্রহণ করুন'
                  : 'Agree to Terms and Privacy Policy',
              activeColor: AppColors.primaryBlue,
              onChanged: onChanged,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    isBn ? 'আমি ' : 'I agree to the ',
                    style: TextStyle(
                      fontSize: 12,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  GestureDetector(
                    onTap: () => _openLegalPolicies(context),
                    child: Text(
                      isBn ? 'সেবার শর্তাবলী' : 'Terms of Service',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: isDark
                            ? const Color(0xFF3898EC)
                            : AppColors.primaryBlue,
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  ),
                  Text(
                    isBn ? ' এবং ' : ' and ',
                    style: TextStyle(
                      fontSize: 12,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  GestureDetector(
                    onTap: () => _openLegalPolicies(context),
                    child: Text(
                      isBn ? 'গোপনীয়তা নীতি' : 'Privacy Policy',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: isDark
                            ? const Color(0xFF3898EC)
                            : AppColors.primaryBlue,
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  ),
                  if (isBn)
                    Text(
                      ' মেনে নিচ্ছি',
                      style: TextStyle(
                        fontSize: 12,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        if (errorText != null) ...[
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              errorText!,
              style: TextStyle(
                fontSize: 11.5,
                color: colorScheme.error,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ],
    );
  }
}
