import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/services/app_language_service.dart';
import '../../../../core/services/app_lock_service.dart';
import '../../../../shared/widgets/app_card.dart';

class AppLockSettingsSection extends StatefulWidget {
  const AppLockSettingsSection({super.key});

  @override
  State<AppLockSettingsSection> createState() => _AppLockSettingsSectionState();
}

class _AppLockSettingsSectionState extends State<AppLockSettingsSection> {
  final AppLockService _service = AppLockService.instance;
  bool _working = false;

  @override
  void initState() {
    super.initState();
    _service.addListener(_refresh);
    unawaited(_service.initialize());
  }

  @override
  void dispose() {
    _service.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  Future<void> _setEnabled(bool enabled) async {
    if (_working) return;
    setState(() => _working = true);
    final success = enabled
        ? await _service.enable()
        : await _service.disable();
    if (!mounted) return;
    setState(() => _working = false);
    if (!success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLanguageService.isBengali
                ? 'ডিভাইস যাচাইকরণ বাতিল হয়েছে বা পাওয়া যাচ্ছে না। অ্যাপ লকের সেটিং বদলায়নি।'
                : 'Device authentication was cancelled or unavailable. App Lock was not changed.',
          ),
        ),
      );
    }
  }

  Future<void> _setTimeout(int? minutes) async {
    if (minutes == null) return;
    final saved = await _service.setTimeoutMinutes(minutes);
    if (!saved && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLanguageService.isBengali
                ? 'অ্যাপ লকের সময়সীমা সংরক্ষণ করা যায়নি।'
                : 'Could not save the app-lock timeout.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isBengali = AppLanguageService.isBengali;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.phonelink_lock_rounded,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isBengali ? 'অ্যাপ লক' : 'App Lock',
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      isBengali
                          ? 'বায়োমেট্রিক অথবা ডিভাইসের PIN, প্যাটার্ন বা পাসকোড দিয়ে এই ডিভাইস সুরক্ষিত রাখুন।'
                          : 'Protect this device with biometrics or its PIN, pattern, or passcode.',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
              Switch.adaptive(
                value: _service.isEnabled,
                onChanged: _working || !_service.isInitialized
                    ? null
                    : _setEnabled,
              ),
            ],
          ),
          if (_working) ...[
            const SizedBox(height: 8),
            const LinearProgressIndicator(),
          ],
          if (_service.isEnabled) ...[
            const Divider(height: 28),
            Row(
              children: [
                Expanded(
                  child: Text(
                    isBengali
                        ? 'SKAVIA ছাড়ার পর লক হবে'
                        : 'Lock after leaving SKAVIA',
                    style: Theme.of(context).textTheme.bodyMedium
                        ?.copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
                DropdownButton<int>(
                  value: _service.timeoutMinutes,
                  underline: const SizedBox.shrink(),
                  onChanged: _setTimeout,
                  items: [
                    DropdownMenuItem(
                      value: 0,
                      child: Text(isBengali ? 'তাৎক্ষণিক' : 'Immediately'),
                    ),
                    DropdownMenuItem(
                      value: 1,
                      child: Text(isBengali ? '১ মিনিট পরে' : 'After 1 minute'),
                    ),
                    DropdownMenuItem(
                      value: 5,
                      child: Text(
                        isBengali ? '৫ মিনিট পরে' : 'After 5 minutes',
                      ),
                    ),
                    DropdownMenuItem(
                      value: 15,
                      child: Text(
                        isBengali ? '১৫ মিনিট পরে' : 'After 15 minutes',
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
          const SizedBox(height: 8),
          Text(
            isBengali
                ? 'আপনার PIN ও বায়োমেট্রিক তথ্য ডিভাইসের অপারেটিং সিস্টেমেই থাকে। এই লক শুধু এই ডিভাইসে অ্যাপের প্রবেশ নিয়ন্ত্রণ করে; অ্যাকাউন্ট ও সার্ভারের সুরক্ষা SKAVIA সাইন-ইন ও ব্যাকএন্ড নীতির উপর নির্ভরশীল।'
                : 'Your PIN and biometric data stay with the device operating system. This lock protects this app on this device; account and server access still rely on SKAVIA sign-in and backend controls.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }
}
