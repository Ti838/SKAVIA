import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/localization/bilingual_text.dart';
import '../../../../core/services/app_language_service.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../../shared/widgets/brand_surface.dart';
import '../../../../shared/widgets/user_avatar.dart';
import '../screens/main_scaffold_screen.dart';
import 'role_switch_bottom_sheet.dart';
import 'theme_picker_sheet.dart';

/// Branded header of the app: who you are, where you are, and what is new.
class DashboardTopAppBar extends StatelessWidget {
  final String? customAvatarUrl;
  final String userName;
  final bool hasUnreadNotifications;
  final int unreadNotificationCount;
  final String currentLocationZone;
  final bool isLocating;
  final bool isGpsVerified;
  final AppRoleMode currentMode;
  final String? customerTypeLabel;
  final Set<AppRoleMode>? authorizedModes;
  final VoidCallback onAvatarTap;
  final VoidCallback onNotificationsTap;
  final VoidCallback onLocationTap;
  final ValueChanged<AppRoleMode> onModeSwitch;
  final ValueChanged<AppRoleMode>? onSetupRole;

  /// True when it already sits on a branded surface, as on the home tab.
  final bool embedded;

  const DashboardTopAppBar({
    super.key,
    required this.customAvatarUrl,
    this.userName = '',
    required this.hasUnreadNotifications,
    this.unreadNotificationCount = 0,
    required this.currentLocationZone,
    required this.isLocating,
    required this.isGpsVerified,
    required this.currentMode,
    this.customerTypeLabel,
    this.authorizedModes,
    required this.onAvatarTap,
    required this.onNotificationsTap,
    required this.onLocationTap,
    required this.onModeSwitch,
    this.onSetupRole,
    this.embedded = false,
  });

  String _roleLabel(AppLocalizations l10n) => switch (currentMode) {
    AppRoleMode.customer => l10n.roleClientShort,
    AppRoleMode.enterprise =>
      customerTypeLabel?.toLowerCase().contains('org') == true
          ? l10n.roleOrganizationShort
          : l10n.roleBusinessShort,
    AppRoleMode.worker => l10n.roleWorkerShort,
  };

  IconData get _roleIcon => switch (currentMode) {
    AppRoleMode.customer => Icons.person_rounded,
    AppRoleMode.enterprise =>
      customerTypeLabel?.toLowerCase().contains('org') == true
          ? Icons.apartment_rounded
          : Icons.business_center_rounded,
    AppRoleMode.worker => Icons.handyman_rounded,
  };

  Widget _circle({
    required String tooltip,
    required VoidCallback onTap,
    required Widget child,
  }) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: AppColors.ink.withValues(alpha: 0.35),
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox.square(dimension: 44, child: Center(child: child)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final isBn = context.isBengali;
    final firstName = userName.trim().split(RegExp(r'\s+')).first;
    final showUnread = hasUnreadNotifications || unreadNotificationCount > 0;

    final identity = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          firstName.isEmpty
              ? context.pick('Welcome', 'স্বাগতম')
              : context.pick('Hello, $firstName', 'হ্যালো, $firstName'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: context.textTheme.titleMedium?.copyWith(
            color: Colors.white,
            fontWeight: FontWeight.w800,
          ),
        ),
        InkWell(
          onTap: onLocationTap,
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (isLocating)
                  const SizedBox.square(
                    dimension: 12,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                else
                  Icon(
                    isGpsVerified
                        ? Icons.my_location_rounded
                        : Icons.location_on_rounded,
                    size: 15,
                    color: AppColors.mint,
                  ),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    currentLocationZone,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.textTheme.bodySmall?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 17,
                  color: Colors.white,
                ),
              ],
            ),
          ),
        ),
      ],
    );

    final rolePill = Material(
      color: AppColors.ink.withValues(alpha: 0.35),
      borderRadius: BorderRadius.circular(22),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => RoleSwitchBottomSheet.show(
          context,
          currentMode: currentMode,
          authorizedModes: authorizedModes,
          onRoleSelected: onModeSwitch,
          onSetupRole: onSetupRole,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(_roleIcon, size: 16, color: AppColors.mint),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  _roleLabel(l10n),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.textTheme.labelMedium?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 5),
              const Icon(
                Icons.swap_horiz_rounded,
                size: 17,
                color: Colors.white,
              ),
            ],
          ),
        ),
      ),
    );

    final languagePill = Material(
      color: AppColors.ink.withValues(alpha: 0.35),
      borderRadius: BorderRadius.circular(22),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: AppLanguageService.toggleLanguage,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
          child: Text(
            isBn ? 'EN' : 'বাংলা',
            maxLines: 1,
            style: context.textTheme.labelMedium?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );

    final content = Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        MediaQuery.paddingOf(context).top + 10,
        16,
        12,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(2),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
                child: UserAvatar(
                  imageUrl: customAvatarUrl,
                  name: userName,
                  radius: 21,
                  onTap: onAvatarTap,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(child: identity),
              const SizedBox(width: 8),
              _circle(
                tooltip: context.pick('Theme', 'থিম'),
                onTap: () => ThemePickerSheet.show(context),
                child: Icon(
                  context.isDarkMode
                      ? Icons.dark_mode_rounded
                      : Icons.light_mode_rounded,
                  size: 20,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 8),
              _circle(
                tooltip: l10n.headerNotificationsTooltip,
                onTap: onNotificationsTap,
                child: Badge(
                  isLabelVisible: showUnread,
                  backgroundColor: AppColors.mint,
                  smallSize: 9,
                  child: const Icon(
                    Icons.notifications_rounded,
                    size: 22,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Align(alignment: Alignment.centerLeft, child: rolePill),
              ),
              const SizedBox(width: 8),
              languagePill,
            ],
          ),
        ],
      ),
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.35,
        child: Material(
          type: MaterialType.transparency,
          child: embedded
              ? content
              : BrandSurface(
                  borderRadius: const BorderRadius.vertical(
                    bottom: Radius.circular(24),
                  ),
                  child: content,
                ),
        ),
      ),
    );
  }
}
