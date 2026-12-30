import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../../../app/theme/app_dimensions.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/storage/local_cache_service.dart';
import '../../../../core/utils/ui_feedback_helper.dart';
import '../../../../shared/widgets/app_app_bar.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../data/datasources/worker_profile_remote_datasource.dart';
import '../../../../core/utils/user_error_text.dart';
import '../../../../core/localization/bilingual_text.dart';

/// Screen allowing specialists to manage their working hours, shifts, and active availability slots.
class AvailabilityCalendarScreen extends StatefulWidget {
  const AvailabilityCalendarScreen({super.key});

  @override
  State<AvailabilityCalendarScreen> createState() =>
      _AvailabilityCalendarScreenState();
}

class _AvailabilityCalendarScreenState
    extends State<AvailabilityCalendarScreen> {
  String get _cacheKey {
    final uid = _safeCurrentUid();
    return uid.isEmpty
        ? 'worker_availability_prefs_v1'
        : 'worker_availability_prefs_${uid}_v1';
  }

  final WorkerProfileRemoteDataSource _dataSource =
      WorkerProfileRemoteDataSource();

  bool _isAvailableForDispatches = true;
  bool _emergencyCallsEnabled = true;
  bool _isSaving = false;

  final Map<String, bool> _days = {
    'Saturday': true,
    'Sunday': true,
    'Monday': true,
    'Tuesday': true,
    'Wednesday': true,
    'Thursday': true,
    'Friday': false,
  };

  final Map<String, bool> _slots = {
    'Morning (08:00 AM – 12:00 PM)': true,
    'Afternoon (12:00 PM – 05:00 PM)': true,
    'Evening (05:00 PM – 09:00 PM)': true,
    'Late Night (09:00 PM – 12:00 AM)': false,
  };

  @override
  void initState() {
    super.initState();
    _loadPreferences();
  }

  String _safeCurrentUid() {
    try {
      return FirebaseAuth.instance.currentUser?.uid ?? '';
    } catch (_) {
      return '';
    }
  }

  Future<void> _loadPreferences() async {
    final uid = _safeCurrentUid();
    final cached = uid.isEmpty
        ? null
        : LocalCacheService.instance.get(_cacheKey);
    if (cached is Map) {
      if (cached['available'] is bool) {
        _isAvailableForDispatches = cached['available'] as bool;
      }
      if (cached['emergency'] is bool) {
        _emergencyCallsEnabled = cached['emergency'] as bool;
      }
      if (cached['days'] is Map) {
        (cached['days'] as Map).forEach((k, v) {
          if (_days.containsKey(k.toString()) && v is bool) {
            _days[k.toString()] = v;
          }
        });
      }
      if (cached['slots'] is Map) {
        (cached['slots'] as Map).forEach((k, v) {
          if (_slots.containsKey(k.toString()) && v is bool) {
            _slots[k.toString()] = v;
          }
        });
      }
    }

    if (uid.isEmpty) return;

    final remote = await _dataSource.fetchAvailabilitySchedule(uid);
    if (!mounted || remote.isEmpty) return;

    setState(() {
      if (remote['available'] is bool) {
        _isAvailableForDispatches = remote['available'] as bool;
      }
      if (remote['emergency'] is bool) {
        _emergencyCallsEnabled = remote['emergency'] as bool;
      }
      final remoteSlots = remote['slots'];
      if (remoteSlots is List && remoteSlots.isNotEmpty) {
        _days.updateAll((_, _) => false);
        _slots.updateAll((_, _) => false);
        for (final row in remoteSlots.whereType<Map>()) {
          final day = row['day_of_week']?.toString() ?? '';
          final startTime = row['start_time']?.toString() ?? '';
          if (_days.containsKey(day)) {
            _days[day] = true;
          }
          for (final entry
              in WorkerProfileRemoteDataSource.shiftTimeWindows.entries) {
            if (startTime.startsWith(entry.value.$1.substring(0, 5))) {
              _slots[entry.key] = true;
            }
          }
        }
      }
    });
  }

  Future<void> _saveAvailability() async {
    if (_isSaving) return;
    setState(() => _isSaving = true);
    try {
      final uid = _safeCurrentUid();
      await _dataSource.saveAvailabilitySchedule(
        userId: uid,
        isAvailable: _isAvailableForDispatches,
        emergencyEnabled: _emergencyCallsEnabled,
        days: Map<String, bool>.from(_days),
        slots: Map<String, bool>.from(_slots),
      );
      if (!mounted) return;
      UiFeedbackHelper.showSuccess(
        context,
        pickText(
          'Working schedule saved! Dispatch availability synced.',
          'কাজের সময়সূচি সংরক্ষণ হয়েছে।',
        ),
      );
    } catch (e) {
      debugPrint('[AvailabilityCalendar] Sync notice: $e');
      if (mounted) {
        UiFeedbackHelper.showError(
          context,
          pickText(
            'Could not sync availability slots. ${userErrorText(e)}',
            'কাজের সময় সংরক্ষণ করা যায়নি। ${userErrorText(e)}',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.skavia;
    final colorScheme = context.colorScheme;
    final activeToggleThumb = context.isDarkMode
        ? tokens.canvasBg
        : Colors.white;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppAppBar(
        title: context.pick('Availability & Shifts', 'কাজের সময় ও শিফট'),
        centerTitle: false,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppDimensions.paddingLarge),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Master Availability Toggle
            Container(
              padding: const EdgeInsets.all(AppDimensions.paddingLarge),
              decoration: BoxDecoration(
                color: _isAvailableForDispatches
                    ? tokens.success.withValues(alpha: 0.12)
                    : tokens.subtleCardBg,
                borderRadius: BorderRadius.circular(AppDimensions.radiusLarge),
                border: Border.all(
                  color: _isAvailableForDispatches
                      ? tokens.success
                      : tokens.border,
                  width: 1.5,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: _isAvailableForDispatches
                          ? tokens.success
                          : tokens.mutedText,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      _isAvailableForDispatches
                          ? Icons.radio_button_checked
                          : Icons.radio_button_off,
                      color: _isAvailableForDispatches
                          ? activeToggleThumb
                          : Colors.white,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _isAvailableForDispatches
                              ? context.pick('On-Duty (Available)', 'কাজে আছি')
                              : context.pick(
                                  'Off-Duty (Paused)',
                                  'কাজে নেই (বিরতি)',
                                ),
                          style: TextStyle(
                            fontFamily: AppTypography.headingFont,
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                            color: colorScheme.onSurface,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _isAvailableForDispatches
                              ? context.pick(
                                  'Receiving nearby customer requests',
                                  'কাছের গ্রাহকদের অনুরোধ পাচ্ছেন',
                                )
                              : context.pick(
                                  'Hidden from new search dispatches',
                                  'নতুন কাজের খোঁজে আপনাকে দেখানো হবে না',
                                ),
                          style: TextStyle(
                            fontSize: 12,
                            color: tokens.secondaryText,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: _isAvailableForDispatches,
                    activeThumbColor: activeToggleThumb,
                    onChanged: (val) =>
                        setState(() => _isAvailableForDispatches = val),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppDimensions.paddingLarge),

            // Emergency Dispatch Toggle
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: tokens.subtleCardBg,
                borderRadius: BorderRadius.circular(AppDimensions.radiusMedium),
                border: Border.all(color: tokens.border),
              ),
              child: Row(
                children: [
                  Icon(Icons.bolt_rounded, color: tokens.brandAccent, size: 24),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.pick('Urgent jobs', 'জরুরি কাজ'),
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                            color: colorScheme.onSurface,
                          ),
                        ),
                        Text(
                          context.pick(
                            'Show that you can take urgent jobs',
                            'আপনি জরুরি কাজ নিতে পারবেন তা দেখান',
                          ),
                          style: TextStyle(
                            fontSize: 11.5,
                            color: tokens.secondaryText,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: _emergencyCallsEnabled,
                    activeThumbColor: tokens.onBrandAccent,
                    onChanged: (val) =>
                        setState(() => _emergencyCallsEnabled = val),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppDimensions.paddingXLarge),

            Text(
              context.pick(
                'Weekly Working Schedule',
                'সাপ্তাহিক কাজের সময়সূচি',
              ),
              style: TextStyle(
                fontFamily: AppTypography.headingFont,
                fontWeight: FontWeight.w800,
                fontSize: 16,
                color: colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: AppDimensions.paddingSmall),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _days.keys.map((day) {
                final isSelected = _days[day]!;
                return FilterChip(
                  label: Text(context.localized(day)),
                  selected: isSelected,
                  selectedColor: tokens.softBlueBg,
                  checkmarkColor: tokens.brandAccent,
                  side: BorderSide(
                    color: isSelected ? tokens.brandAccent : tokens.border,
                  ),
                  labelStyle: TextStyle(
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                    color: isSelected
                        ? tokens.brandAccent
                        : colorScheme.onSurface,
                    fontSize: 12.5,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  onSelected: (val) => setState(() => _days[day] = val),
                );
              }).toList(),
            ),
            const SizedBox(height: AppDimensions.paddingXLarge),

            Text(
              context.pick('Active Work Slots', 'কাজের সময়'),
              style: TextStyle(
                fontFamily: AppTypography.headingFont,
                fontWeight: FontWeight.w800,
                fontSize: 16,
                color: colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: AppDimensions.paddingSmall),
            ..._slots.keys.map((slot) {
              final isEnabled = _slots[slot]!;
              return CheckboxListTile(
                value: isEnabled,
                title: Text(
                  context.localized(slot),
                  style: TextStyle(
                    fontSize: 13.5,
                    color: colorScheme.onSurface,
                  ),
                ),
                activeColor: tokens.brandAccent,
                checkColor: tokens.onBrandAccent,
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                onChanged: (val) {
                  if (val != null) setState(() => _slots[slot] = val);
                },
              );
            }),
            const SizedBox(height: AppDimensions.paddingXLarge),

            AppButton(
              text: _isSaving
                  ? context.pick('Saving...', 'সংরক্ষণ হচ্ছে...')
                  : context.pick(
                      'Save Availability Preferences',
                      'কাজের সময় সংরক্ষণ করুন',
                    ),
              isLoading: _isSaving,
              onPressed: _isSaving ? null : _saveAvailability,
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
