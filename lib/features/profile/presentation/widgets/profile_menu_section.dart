import 'package:flutter/material.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../app/theme/app_dimensions.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/localization/bilingual_text.dart';
import '../../../../shared/enums/app_role_mode.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../customer/presentation/widgets/my_requirements_sheet.dart';
import '../../../organization/presentation/widgets/organization_profile_sheet.dart';
import '../controllers/profile_controller.dart';

class _MenuItem {
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;

  const _MenuItem(this.icon, this.title, this.onTap, {this.subtitle});
}

/// The profile menu, grouped by what the person wants to do.
class ProfileMenuSection extends StatelessWidget {
  final ProfileController profileController;
  final AppRoleMode currentMode;
  final VoidCallback onOpenProjects;
  final VoidCallback onCallHelpline;
  final VoidCallback onSwitchRole;
  final VoidCallback onLogout;

  const ProfileMenuSection({
    super.key,
    required this.profileController,
    required this.currentMode,
    required this.onOpenProjects,
    required this.onCallHelpline,
    required this.onSwitchRole,
    required this.onLogout,
  });

  Widget _group(BuildContext context, String title, List<_MenuItem> items) {
    final tokens = context.skavia;
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8),
            child: Semantics(
              header: true,
              child: Text(
                title,
                style: context.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          Material(
            color: tokens.cardBg,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
              side: BorderSide(color: tokens.border),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (final (index, item) in items.indexed) ...[
                  if (index > 0)
                    Divider(height: 1, indent: 52, color: tokens.border),
                  _tile(context, item),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _tile(BuildContext context, _MenuItem item) {
    final tokens = context.skavia;
    return InkWell(
      onTap: item.onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            children: [
              Icon(item.icon, size: 22, color: tokens.brandAccent),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      style: context.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: context.colorScheme.onSurface,
                      ),
                    ),
                    if (item.subtitle != null)
                      Text(
                        item.subtitle!,
                        style: context.textTheme.bodySmall?.copyWith(
                          color: tokens.secondaryText,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: tokens.mutedText,
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final isWorker = currentMode == AppRoleMode.worker;
    final isOrganization =
        currentMode == AppRoleMode.enterprise &&
        (profileController.profile?.customerType.toLowerCase().contains(
              'org',
            ) ??
            false);
    final userId = profileController.profile?.id ?? '';

    void open(String route, {Object? arguments}) =>
        Navigator.pushNamed(context, route, arguments: arguments);

    final nidStatus = switch (profileController.profile?.verificationStatus) {
      'verified' => context.pick('Verified', 'যাচাইকৃত'),
      'pending' => context.pick('Under review', 'যাচাই চলছে'),
      _ => context.pick('Not verified yet', 'এখনও যাচাই হয়নি'),
    };

    final transactions = _MenuItem(
      Icons.receipt_long_outlined,
      context.pick('Payments and invoices', 'পেমেন্ট ও ইনভয়েস'),
      () => open(AppRoutes.transactionHistory),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (isWorker)
          _group(context, context.pick('Work', 'কাজ'), [
            _MenuItem(
              Icons.work_outline_rounded,
              context.pick('My jobs', 'আমার কাজ'),
              () => open(AppRoutes.myJobs),
              subtitle: context.pick(
                'Active, completed and cancelled',
                'চলমান, সম্পন্ন ও বাতিল',
              ),
            ),
            _MenuItem(
              Icons.account_balance_wallet_outlined,
              context.pick('Earnings and withdrawals', 'আয় ও টাকা উত্তোলন'),
              () => open(AppRoutes.workerEarnings),
            ),
            _MenuItem(
              Icons.badge_outlined,
              context.pick(
                'Work profile, skills and rate',
                'কাজের প্রোফাইল, দক্ষতা ও রেট',
              ),
              () => open(AppRoutes.workerProfile, arguments: {'isEdit': true}),
            ),
            _MenuItem(
              Icons.calendar_month_outlined,
              context.pick('Working hours', 'কাজের সময়সূচি'),
              () => open(AppRoutes.availabilityCalendar),
            ),
            _MenuItem(
              Icons.photo_library_outlined,
              context.pick('Work samples', 'কাজের নমুনা'),
              () => open(AppRoutes.portfolioManagement),
            ),
            _MenuItem(
              Icons.star_outline_rounded,
              l10n.workerReputationTitle,
              () => open(AppRoutes.workerReputation),
            ),
            transactions,
          ])
        else
          _group(
            context,
            context.pick('Bookings and payments', 'বুকিং ও পেমেন্ট'),
            [
              _MenuItem(
                Icons.event_note_outlined,
                context.pick('My bookings', 'আমার বুকিং'),
                () => open(AppRoutes.myBookings),
                subtitle: context.pick(
                  'Active, completed and cancelled',
                  'চলমান, সম্পন্ন ও বাতিল',
                ),
              ),
              if (userId.isNotEmpty && userId != 'guest')
                _MenuItem(
                  Icons.assignment_outlined,
                  context.pick(
                    'My requests and offers',
                    'আমার অনুরোধ ও প্রস্তাব',
                  ),
                  () => MyRequirementsSheet.show(context, clientId: userId),
                ),
              _MenuItem(
                Icons.bookmark_border_rounded,
                context.pick('Saved specialists', 'সেভ করা বিশেষজ্ঞ'),
                () => open(AppRoutes.savedWorkers),
              ),
              transactions,
            ],
          ),
        _group(context, context.pick('Projects and teams', 'প্রজেক্ট ও টিম'), [
          if (isOrganization)
            _MenuItem(
              Icons.apartment_rounded,
              context.pick(
                'Organization profile & members',
                'প্রতিষ্ঠানের প্রোফাইল ও সদস্য',
              ),
              () => OrganizationProfileSheet.show(
                context,
                initialCompanyName: profileController.profile?.companyName,
              ),
              subtitle: context.pick(
                'Members, invitations, roles and reports',
                'সদস্য, আমন্ত্রণ, ভূমিকা ও রিপোর্ট',
              ),
            )
          else if (userId.isNotEmpty && userId != 'guest')
            _MenuItem(
              Icons.mail_outline_rounded,
              context.pick('Organization invitations', 'প্রতিষ্ঠানের আমন্ত্রণ'),
              () => open(AppRoutes.organizationWorkspace),
              subtitle: context.pick(
                'Accept invitations and open your organization',
                'আমন্ত্রণ গ্রহণ করুন ও আপনার প্রতিষ্ঠান দেখুন',
              ),
            ),
          _MenuItem(
            Icons.folder_outlined,
            context.pick('Current project', 'চলমান প্রজেক্ট'),
            onOpenProjects,
          ),
          _MenuItem(
            Icons.collections_bookmark_outlined,
            context.pick('All projects', 'সব প্রজেক্ট'),
            () => open(AppRoutes.projectShowcase),
          ),
          _MenuItem(
            Icons.groups_outlined,
            context.pick('Find a team', 'টিম খুঁজুন'),
            () => open(AppRoutes.teamDiscovery),
          ),
        ]),
        _group(context, context.pick('Account', 'অ্যাকাউন্ট'), [
          _MenuItem(
            Icons.person_outline_rounded,
            l10n.profileEditPersonalDetails,
            () => open(
              AppRoutes.editDetailedProfile,
              arguments: profileController,
            ),
          ),
          _MenuItem(
            Icons.location_on_outlined,
            l10n.profileSavedAddresses,
            () => open(AppRoutes.savedAddresses, arguments: profileController),
          ),
          _MenuItem(
            Icons.verified_user_outlined,
            context.pick('National ID (NID)', 'জাতীয় পরিচয়পত্র (NID)'),
            () => open(AppRoutes.nidVerification, arguments: profileController),
            subtitle: nidStatus,
          ),
          _MenuItem(
            Icons.shield_outlined,
            l10n.profilePrivacySecurity,
            () => open(AppRoutes.privacySecurity, arguments: profileController),
            subtitle: context.pick(
              'Password, devices and privacy',
              'পাসওয়ার্ড, ডিভাইস ও গোপনীয়তা',
            ),
          ),
          _MenuItem(
            Icons.swap_horiz_rounded,
            l10n.switchAccountMode,
            onSwitchRole,
          ),
        ]),
        _group(context, context.pick('App', 'অ্যাপ'), [
          _MenuItem(
            Icons.notifications_none_rounded,
            l10n.settingsNotifications,
            () => open(
              AppRoutes.notificationPreferences,
              arguments: profileController,
            ),
          ),
          _MenuItem(
            Icons.settings_outlined,
            l10n.profileSettings,
            () => open(AppRoutes.settings),
            subtitle: context.pick(
              'Language, theme and app lock',
              'ভাষা, থিম ও অ্যাপ লক',
            ),
          ),
        ]),
        _group(context, context.pick('Help', 'সাহায্য'), [
          _MenuItem(
            Icons.help_outline_rounded,
            l10n.profileHelpSupport,
            () => open(AppRoutes.supportFaq),
          ),
          _MenuItem(
            Icons.report_problem_outlined,
            context.pick('Complaints and tickets', 'অভিযোগ ও টিকেট'),
            () => open(AppRoutes.submitComplaint),
          ),
          _MenuItem(
            Icons.support_agent_rounded,
            context.pick('Contact support', 'সাপোর্টে যোগাযোগ'),
            onCallHelpline,
          ),
          _MenuItem(
            Icons.info_outline_rounded,
            l10n.profileAboutSkavia,
            () => open(AppRoutes.aboutSkavia),
          ),
        ]),
        AppButton(
          text: l10n.authSignOut,
          variant: AppButtonVariant.outline,
          onPressed: onLogout,
        ),
      ],
    );
  }
}
