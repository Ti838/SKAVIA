import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimensions.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/network/offline_sync_queue_manager.dart';
import '../../../../core/services/app_language_service.dart';
import '../../../../core/storage/local_cache_service.dart';
import '../../../../core/utils/ui_feedback_helper.dart';
import '../../../../shared/dialogs/account_deletion_dialog.dart';
import '../../../../shared/dialogs/confirmation_dialog.dart';
import '../../../../shared/widgets/app_app_bar.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../authentication/presentation/controllers/auth_controller.dart';
import '../controllers/profile_controller.dart';
import '../widgets/settings_account_security_section.dart';
import '../widgets/app_lock_settings_section.dart';
import '../widgets/settings_appearance_section.dart';
import '../widgets/settings_storage_sync_section.dart';
import '../widgets/settings_support_legal_section.dart';
import '../../../../core/localization/bilingual_text.dart';
import '../../../../core/utils/formatters.dart';

class SettingsScreen extends StatefulWidget {
  final AuthController? authController;
  final ProfileController? profileController;

  const SettingsScreen({
    super.key,
    this.authController,
    this.profileController,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  AuthController? _ownedAuth;
  bool _isSyncing = false;

  AuthController get _auth =>
      widget.authController ?? (_ownedAuth ??= AuthController());

  ProfileController get _profileController =>
      widget.profileController ?? ProfileController.shared;

  @override
  void initState() {
    super.initState();
    _profileController.loadCurrentUserIfNeeded();
  }

  @override
  void dispose() {
    _ownedAuth?.dispose();
    super.dispose();
  }

  Future<void> _callHelpline() async {
    final hasPhone = AppConstants.supportHelpline.trim().isNotEmpty;
    final uri = hasPhone
        ? Uri(scheme: 'tel', path: AppConstants.supportHelpline.trim())
        : Uri(
            scheme: 'mailto',
            path: AppConstants.supportEmail,
            queryParameters: {'subject': 'SKAVIA Support Request'},
          );
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri);
        return;
      }
    } catch (_) {}
    if (mounted) {
      UiFeedbackHelper.showInfo(
        context,
        hasPhone
            ? pickText(
                'Helpline: ${AppConstants.supportHelpline}',
                'হেল্পলাইন: ${AppConstants.supportHelpline}',
              )
            : pickText(
                'Support Email: ${AppConstants.supportEmail}',
                'সাপোর্ট ইমেইল: ${AppConstants.supportEmail}',
              ),
      );
    }
  }

  Future<void> _syncNow() async {
    if (_isSyncing) return;
    setState(() => _isSyncing = true);
    final processed = await OfflineSyncQueueManager.instance.processQueue();
    if (!mounted) return;
    setState(() => _isSyncing = false);
    UiFeedbackHelper.showSuccess(
      context,
      processed > 0
          ? pickText(
              'Synced $processed queued offline change(s).',
              'অফলাইনে রাখা ${Formatters.toBengaliDigits(processed)}টি পরিবর্তন সিঙ্ক হয়েছে।',
            )
          : pickText(
              'All queued changes are up to date.',
              'সব পরিবর্তন সিঙ্ক করা আছে।',
            ),
    );
  }

  Future<void> _clearCache() async {
    final confirmed = await ConfirmationDialog.show(
      context,
      title: pickText('Clear Cached Data?', 'ক্যাশ মুছবেন?'),
      message: pickText(
        'This removes locally cached service catalogs and stats. Your account and pending sync items are preserved.',
        'ফোনে রাখা সার্ভিসের তালিকা ও পরিসংখ্যান মুছে যাবে। আপনার অ্যাকাউন্ট ও সিঙ্ক বাকি থাকা তথ্য থাকবে।',
      ),
      confirmText: pickText('Clear Cache', 'ক্যাশ মুছুন'),
      isDestructive: true,
    );
    if (confirmed == true && mounted) {
      LocalCacheService.instance.clear();
      UiFeedbackHelper.showInfo(
        context,
        pickText('Local cache cleared.', 'ক্যাশ মুছে ফেলা হয়েছে।'),
      );
      setState(() {});
    }
  }

  Future<void> _confirmSignOut() async {
    final confirmed = await ConfirmationDialog.show(
      context,
      title: pickText('Sign Out?', 'সাইন আউট করবেন?'),
      message: pickText(
        'Are you sure you want to log out of your SKAVIA account?',
        'আপনি কি SKAVIA অ্যাকাউন্ট থেকে সাইন আউট করতে চান?',
      ),
      confirmText: pickText('Log Out', 'সাইন আউট'),
      isDestructive: true,
    );
    if (confirmed == true && mounted) {
      await _auth.logout();
      if (mounted) {
        Navigator.of(context)
            .pushNamedAndRemoveUntil('/login', (route) => false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppAppBar(
        title: context.pick('Settings & Preferences', 'সেটিংস ও পছন্দ'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppDimensions.paddingLarge),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SettingsAppearanceSection(),
              const SizedBox(height: 20),
              SettingsAccountSecuritySection(
                profileController: _profileController,
              ),
              const SizedBox(height: 20),
              const AppLockSettingsSection(),
              const SizedBox(height: 20),
              SettingsStorageSyncSection(
                isSyncing: _isSyncing,
                onSyncNow: _syncNow,
                onClearCache: _clearCache,
              ),
              const SizedBox(height: 20),
              SettingsSupportLegalSection(onCallHelpline: _callHelpline),
              const SizedBox(height: 20),
              AppCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(
                        Icons.delete_forever_rounded,
                        color: AppColors.errorRed,
                      ),
                      title: Text(
                        AppLanguageService.tr('delete_account'),
                        style: const TextStyle(
                          color: AppColors.errorRed,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => AccountDeletionDialog.show(
                        context,
                        authController: _auth,
                      ),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(
                        Icons.logout_rounded,
                        color: AppColors.errorRed,
                      ),
                      title: Text(
                        AppLanguageService.tr('logout'),
                        style: const TextStyle(
                          color: AppColors.errorRed,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      onTap: _confirmSignOut,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }
}
