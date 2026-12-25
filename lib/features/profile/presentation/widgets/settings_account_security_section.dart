import 'package:flutter/material.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../shared/widgets/app_card.dart';
import '../controllers/profile_controller.dart';
import '../../../../core/localization/bilingual_text.dart';

/// Navigation section for Account & Security tiles in SettingsScreen.
class SettingsAccountSecuritySection extends StatelessWidget {
  final ProfileController profileController;

  const SettingsAccountSecuritySection({
    super.key,
    required this.profileController,
  });

  Widget _navTile(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    final tokens = context.skavia;
    return ListTile(
      leading: Icon(icon, color: tokens.brandAccent),
      title: Text(
        title,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w700,
          color: colorScheme.onSurface,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: TextStyle(fontSize: 11.5, color: colorScheme.onSurfaceVariant),
      ),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: onTap,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final tokens = context.skavia;
    final isBn = context.isBengali;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          isBn ? 'অ্যাকাউন্ট ও নিরাপত্তা' : 'Account & Security',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: colorScheme.onSurface,
          ),
        ),
        const SizedBox(height: 8),
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              _navTile(
                context,
                icon: Icons.person_outline_rounded,
                title: isBn ? 'ব্যক্তিগত তথ্য' : 'Personal Details',
                subtitle: context.pick(
                  'Name, birthday, emergency contact & company',
                  'নাম, জন্মদিন, জরুরি যোগাযোগ ও প্রতিষ্ঠান',
                ),
                onTap: () => Navigator.pushNamed(
                  context,
                  AppRoutes.editDetailedProfile,
                  arguments: profileController,
                ),
              ),
              Divider(color: tokens.subtleBorder, height: 1),
              _navTile(
                context,
                icon: Icons.location_on_outlined,
                title: isBn ? 'সংরক্ষিত ঠিকানা' : 'Saved Addresses',
                subtitle: context.pick(
                  'Home, office & default dispatch zones',
                  'বাসা, অফিস ও সার্ভিসের প্রধান এলাকা',
                ),
                onTap: () => Navigator.pushNamed(
                  context,
                  AppRoutes.savedAddresses,
                  arguments: profileController,
                ),
              ),
              Divider(color: tokens.subtleBorder, height: 1),
              _navTile(
                context,
                icon: Icons.notifications_active_outlined,
                title: isBn
                    ? 'নোটিফিকেশন ও শব্দ'
                    : 'Notifications, Chime & Haptics',
                subtitle: context.pick(
                  'Channels, custom alert chime & vibration',
                  'মাধ্যম, শব্দ ও ভাইব্রেশন',
                ),
                onTap: () => Navigator.pushNamed(
                  context,
                  AppRoutes.notificationPreferences,
                  arguments: profileController,
                ),
              ),
              Divider(color: tokens.subtleBorder, height: 1),
              _navTile(
                context,
                icon: Icons.shield_outlined,
                title: isBn ? 'প্রাইভেসি ও নিরাপত্তা' : 'Privacy & Security',
                subtitle: context.pick(
                  'Active devices, password reset & deactivation',
                  'সক্রিয় ডিভাইস, পাসওয়ার্ড রিসেট ও অ্যাকাউন্ট বন্ধ',
                ),
                onTap: () => Navigator.pushNamed(
                  context,
                  AppRoutes.privacySecurity,
                  arguments: profileController,
                ),
              ),
              Divider(color: tokens.subtleBorder, height: 1),
              _navTile(
                context,
                icon: Icons.receipt_long_outlined,
                title: isBn
                    ? 'লেনদেনের ইতিহাস ও ইনভয়েস'
                    : 'Transaction History & Invoices',
                subtitle: context.pick(
                  'Payment receipts and escrow settlements',
                  'পেমেন্টের রসিদ ও এসক্রোর হিসাব',
                ),
                onTap: () =>
                    Navigator.pushNamed(context, AppRoutes.transactionHistory),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
