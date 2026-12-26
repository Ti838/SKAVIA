import 'package:flutter/material.dart';

import '../../../../app/theme/app_dimensions.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../shared/motion/sakuga_physics.dart';
import '../../../../shared/motion/sakuga_pressable.dart';
import '../../../../shared/widgets/brand_surface.dart';
import '../screens/main_scaffold_screen.dart';

/// 5-Tab Bottom Navigation Bar for SKAVIA.
/// Uses Material 3 pill active indicator, WCAG-verified colors, single-tap
/// responsive press physics, and concise non-truncating labels at 320dp.
class SkaviaNavDestination {
  final int index;
  final IconData activeIcon;
  final IconData inactiveIcon;
  final String label;

  const SkaviaNavDestination({
    required this.index,
    required this.activeIcon,
    required this.inactiveIcon,
    required this.label,
  });
}

List<SkaviaNavDestination> buildSkaviaNavDestinations(
  BuildContext context,
  AppRoleMode currentMode,
) {
  final l10n = context.l10n;
  return [
    SkaviaNavDestination(
      index: 0,
      activeIcon: Icons.home_rounded,
      inactiveIcon: Icons.home_outlined,
      label: l10n.navHome,
    ),
    SkaviaNavDestination(
      index: 1,
      activeIcon: currentMode == AppRoleMode.worker
          ? Icons.work_rounded
          : Icons.grid_view_rounded,
      inactiveIcon: currentMode == AppRoleMode.worker
          ? Icons.work_outline_rounded
          : Icons.grid_view_outlined,
      label: currentMode == AppRoleMode.worker
          ? l10n.navRequests
          : l10n.navServices,
    ),
    SkaviaNavDestination(
      index: 2,
      activeIcon: Icons.chat_bubble_rounded,
      inactiveIcon: Icons.chat_bubble_outline_rounded,
      label: l10n.navMessages,
    ),
    SkaviaNavDestination(
      index: 3,
      activeIcon: currentMode == AppRoleMode.customer
          ? Icons.campaign_rounded
          : Icons.folder_rounded,
      inactiveIcon: currentMode == AppRoleMode.customer
          ? Icons.campaign_outlined
          : Icons.folder_outlined,
      label: currentMode == AppRoleMode.customer
          ? l10n.navFeed
          : l10n.navProjects,
    ),
    SkaviaNavDestination(
      index: 4,
      activeIcon: Icons.person_rounded,
      inactiveIcon: Icons.person_outline_rounded,
      label: l10n.navProfile,
    ),
  ];
}

/// Adaptive Tablet/iPad & Desktop Navigation Rail sharing the exact destination registry.
class DashboardNavigationRail extends StatelessWidget {
  final int currentIndex;
  final AppRoleMode currentMode;
  final ValueChanged<int> onTabSelected;
  final bool extended;

  const DashboardNavigationRail({
    super.key,
    required this.currentIndex,
    required this.currentMode,
    required this.onTabSelected,
    this.extended = false,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final tokens = context.skavia;
    final items = buildSkaviaNavDestinations(context, currentMode);

    return NavigationRail(
      selectedIndex: currentIndex,
      extended: extended,
      backgroundColor: colorScheme.surface,
      indicatorColor: colorScheme.primaryContainer,
      selectedIconTheme: IconThemeData(color: colorScheme.onPrimaryContainer),
      unselectedIconTheme: IconThemeData(color: tokens.secondaryText),
      selectedLabelTextStyle: Theme.of(context).textTheme.labelMedium
          ?.copyWith(fontWeight: FontWeight.w700, color: colorScheme.primary),
      unselectedLabelTextStyle: Theme.of(context).textTheme.labelMedium
          ?.copyWith(color: tokens.secondaryText),
      onDestinationSelected: onTabSelected,
      destinations: items
          .map(
            (d) => NavigationRailDestination(
              icon: Icon(d.inactiveIcon),
              selectedIcon: Icon(d.activeIcon),
              label: Text(d.label),
            ),
          )
          .toList(),
    );
  }
}

class DashboardBottomNavBar extends StatelessWidget {
  final int currentIndex;
  final AppRoleMode currentMode;
  final ValueChanged<int> onTabSelected;

  const DashboardBottomNavBar({
    super.key,
    required this.currentIndex,
    required this.currentMode,
    required this.onTabSelected,
  });

  Widget _buildNavItem(
    BuildContext context, {
    required int index,
    required IconData activeIcon,
    required IconData inactiveIcon,
    required String label,
  }) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = context.skavia;
    final isSelected = currentIndex == index;

    return Expanded(
      child: Semantics(
        label: label,
        selected: isSelected,
        button: true,
        child: SakugaPressable(
          intensity: SakugaIntensity.subtle,
          emitVfx: false,
          child: InkWell(
            onTap: () => onTabSelected(index),
            borderRadius: BorderRadius.circular(AppDimensions.radiusMd),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    curve: Curves.easeOutCubic,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      gradient: isSelected ? ribbonGradients.first : null,
                      borderRadius: AppDimensions.roundedPill,
                    ),
                    child: Icon(
                      isSelected ? activeIcon : inactiveIcon,
                      size: 22,
                      color: isSelected ? Colors.white : tokens.secondaryText,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontSize: 11,
                      fontWeight: isSelected
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: isSelected
                          ? colorScheme.primary
                          : tokens.secondaryText,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.skavia;
    final items = buildSkaviaNavDestinations(context, currentMode);

    // Five tabs share the width, so very large text would only cut the names.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.25,
      child: Material(
        type: MaterialType.transparency,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: tokens.cardBg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            boxShadow: const [
              BoxShadow(
                color: Color(0x1F0134AB),
                blurRadius: 24,
                offset: Offset(0, -6),
              ),
            ],
          ),
          child: SafeArea(
            top: false,
            child: Row(
              children: items
                  .map(
                    (d) => _buildNavItem(
                      context,
                      index: d.index,
                      activeIcon: d.activeIcon,
                      inactiveIcon: d.inactiveIcon,
                      label: d.label,
                    ),
                  )
                  .toList(),
            ),
          ),
        ),
      ),
    );
  }
}
