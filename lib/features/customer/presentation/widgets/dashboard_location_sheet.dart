import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../core/services/location_service.dart';
import '../../../../core/localization/bilingual_text.dart';

/// Interactive Dhaka Zone Selector and real-time GPS refresh bottom sheet.
class DashboardLocationSheet extends StatelessWidget {
  final String currentLocationZone;
  final ValueChanged<String> onZoneSelected;
  final VoidCallback onDetectGps;

  const DashboardLocationSheet({
    super.key,
    required this.currentLocationZone,
    required this.onZoneSelected,
    required this.onDetectGps,
  });

  static void show(
    BuildContext context, {
    required String currentLocationZone,
    required ValueChanged<String> onZoneSelected,
    required VoidCallback onDetectGps,
  }) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => DashboardLocationSheet(
        currentLocationZone: currentLocationZone,
        onZoneSelected: onZoneSelected,
        onDetectGps: onDetectGps,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: EdgeInsets.zero,
      child: SafeArea(
        child: SingleChildScrollView(
          physics: const ClampingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: colorScheme.outlineVariant,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      context.pick(
                        'Select Service Location',
                        'সার্ভিসের জায়গা বেছে নিন',
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: colorScheme.onSurface,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: colorScheme.surfaceContainerHighest,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.close_rounded,
                        size: 20,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                context.pick(
                  'SKAVIA dispatches verified local technicians across Dhaka metropolitan zones.',
                  'SKAVIA ঢাকা মহানগরের বিভিন্ন এলাকায় যাচাইকৃত স্থানীয় টেকনিশিয়ান পাঠায়।',
                ),
                style: TextStyle(
                  fontSize: 12,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 16),

              // Button to trigger real hardware GPS refresh
              InkWell(
                onTap: () {
                  Navigator.pop(context);
                  onDetectGps();
                },
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primarySky.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: AppColors.primarySky.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: const BoxDecoration(
                          color: AppColors.primaryRoyal,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.my_location_rounded,
                          color: Colors.white,
                          size: 16,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              context.pick(
                                'Detect Real GPS Location',
                                'জিপিএস দিয়ে জায়গা খুঁজুন',
                              ),
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: AppColors.primaryRoyal,
                              ),
                            ),
                            Text(
                              context.pick(
                                'Auto-locate via hardware GPS sensor',
                                'ফোনের জিপিএস দিয়ে নিজে থেকেই জায়গা বের করুন',
                              ),
                              style: TextStyle(
                                fontSize: 11,
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.arrow_forward_ios_rounded,
                        size: 12,
                        color: AppColors.primaryRoyal,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),

              Text(
                context.pick('Dhaka Operating Zones', 'ঢাকায় সার্ভিসের এলাকা'),
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 10),

              // Grid of selectable Dhaka zones
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: LocationService.dhakaZones.map((zone) {
                  final isSelected =
                      currentLocationZone.toLowerCase() == zone.toLowerCase();
                  return InkWell(
                    onTap: () {
                      Navigator.pop(context);
                      onZoneSelected(zone);
                    },
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? AppColors.primaryRoyal
                            : colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: isSelected
                              ? AppColors.primaryRoyal
                              : colorScheme.outlineVariant,
                        ),
                      ),
                      child: Text(
                        zone,
                        style: TextStyle(
                          color: isSelected
                              ? Colors.white
                              : colorScheme.onSurface,
                          fontWeight: isSelected
                              ? FontWeight.w800
                              : FontWeight.w600,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
