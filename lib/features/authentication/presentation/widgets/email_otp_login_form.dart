import 'package:flutter/material.dart';

import '../../../../app/theme/app_dimensions.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/utils/validators.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../controllers/auth_controller.dart';

/// Form inputs and submission button for passwordless Email 6-digit OTP authentication.
class EmailOtpLoginForm extends StatelessWidget {
  final TextEditingController emailController;
  final AuthController authController;
  final VoidCallback onSendOtp;

  const EmailOtpLoginForm({
    super.key,
    required this.emailController,
    required this.authController,
    required this.onSendOtp,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = context.l10n;
    final isBn = context.isBengali;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppTextField(
          controller: emailController,
          label: l10n.authEmail,
          hint: 'you@gmail.com',
          keyboardType: TextInputType.emailAddress,
          prefixIcon: Icon(
            Icons.mark_email_read_outlined,
            color: colorScheme.onSurfaceVariant,
            size: 20,
          ),
          validator: Validators.email,
        ),
        const SizedBox(height: 12),
        Text(
          isBn
              ? 'আপনার ইমেইল ইনবক্সে তাৎক্ষণিক ৬-সংখ্যার লগইন ওটিপি কোড পাঠানো হবে।'
              : 'We will send a 6-digit verification code directly to your email inbox.',
          style: TextStyle(
            fontSize: 12,
            height: 1.4,
            color: colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 22),
        ListenableBuilder(
          listenable: authController,
          builder: (context, _) {
            return ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 52),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: authController.isLoading ? null : onSendOtp,
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      vertical: 14,
                      horizontal: 16,
                    ),
                    backgroundColor: colorScheme.primary,
                    foregroundColor: colorScheme.onPrimary,
                    elevation: 0,
                    shape: const RoundedRectangleBorder(
                      borderRadius: AppDimensions.roundedControl,
                    ),
                  ),
                  child: authController.isLoading
                      ? SizedBox(
                          height: 22,
                          width: 22,
                          child: CircularProgressIndicator(
                            color: colorScheme.onPrimary,
                            strokeWidth: 2.5,
                          ),
                        )
                      : Text(
                          isBn ? 'ইমেইলে ওটিপি পাঠান' : 'Send Email OTP',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}
