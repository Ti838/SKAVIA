import 'package:flutter/material.dart';

import '../../../../app/theme/app_dimensions.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/localization/bilingual_text.dart';
import '../../../../core/utils/ui_feedback_helper.dart';
import '../../../../shared/widgets/app_app_bar.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../../authentication/presentation/controllers/auth_controller.dart';

/// Lets a signed-in person replace their password after entering the current one.
class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  static const _minLength = 8;

  final _formKey = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();
  final _auth = AuthController();

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _confirm.dispose();
    _auth.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final ok = await _auth.changePassword(
      currentPassword: _current.text,
      newPassword: _next.text,
    );
    if (!mounted) return;
    if (!ok) {
      UiFeedbackHelper.showError(
        context,
        _auth.errorMessage ??
            pickText(
              'Could not change your password.',
              'পাসওয়ার্ড বদলানো যায়নি।',
            ),
      );
      return;
    }
    UiFeedbackHelper.showSuccess(
      context,
      pickText('Password changed.', 'পাসওয়ার্ড বদলানো হয়েছে।'),
    );
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppAppBar(
        title: context.pick('Change password', 'পাসওয়ার্ড বদলান'),
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(AppDimensions.paddingLarge),
            children: [
              Text(
                context.pick(
                  'Enter your current password, then choose a new one.',
                  'বর্তমান পাসওয়ার্ড লিখুন, তারপর নতুনটি দিন।',
                ),
                style: context.textTheme.bodyMedium?.copyWith(
                  color: context.skavia.secondaryText,
                ),
              ),
              const SizedBox(height: 20),
              AppTextField(
                controller: _current,
                label: context.pick('Current password', 'বর্তমান পাসওয়ার্ড'),
                isPassword: true,
                validator: (value) => (value ?? '').isEmpty
                    ? pickText(
                        'Enter your current password',
                        'বর্তমান পাসওয়ার্ড লিখুন',
                      )
                    : null,
              ),
              const SizedBox(height: 14),
              AppTextField(
                controller: _next,
                label: context.pick('New password', 'নতুন পাসওয়ার্ড'),
                isPassword: true,
                validator: (value) {
                  final text = value ?? '';
                  if (text.length < _minLength) {
                    return pickText(
                      'Use at least 8 characters',
                      'অন্তত ৮টি অক্ষর দিন',
                    );
                  }
                  if (text == _current.text) {
                    return pickText(
                      'Choose a password you are not using now',
                      'এখনকার পাসওয়ার্ড থেকে আলাদা কিছু দিন',
                    );
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),
              AppTextField(
                controller: _confirm,
                label: context.pick(
                  'Repeat new password',
                  'নতুন পাসওয়ার্ড আবার লিখুন',
                ),
                isPassword: true,
                validator: (value) => value == _next.text
                    ? null
                    : pickText(
                        'The two passwords do not match',
                        'দুটি পাসওয়ার্ড মিলছে না',
                      ),
              ),
              const SizedBox(height: 24),
              ListenableBuilder(
                listenable: _auth,
                builder: (context, _) => AppButton(
                  text: context.pick('Change password', 'পাসওয়ার্ড বদলান'),
                  isLoading: _auth.isLoading,
                  onPressed: _submit,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
