import 'package:flutter/material.dart';

import '../../../../app/theme/app_dimensions.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/services/notification_service.dart';
import '../../../../core/services/sound_haptic_preferences.dart';
import '../../../../core/utils/ui_feedback_helper.dart';
import '../../../../shared/motion/sakuga_toggle.dart';
import '../../../../shared/widgets/app_app_bar.dart';
import '../../../../shared/widgets/app_card.dart';
import '../controllers/profile_controller.dart';
import '../../../../core/localization/bilingual_text.dart';

class NotificationPreferencesScreen extends StatefulWidget {
  final ProfileController controller;

  const NotificationPreferencesScreen({super.key, required this.controller});

  @override
  State<NotificationPreferencesScreen> createState() =>
      _NotificationPreferencesScreenState();
}

class _NotificationPreferencesScreenState
    extends State<NotificationPreferencesScreen> {
  @override
  void initState() {
    super.initState();
    widget.controller.loadCurrentUserIfNeeded();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final tokens = context.skavia;
    final soundPrefs = SoundHapticPreferences.instance;

    return Scaffold(
      appBar: AppAppBar(
        title: context.pick('Notification Preferences', 'নোটিফিকেশন সেটিংস'),
      ),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: Listenable.merge([widget.controller, soundPrefs]),
          builder: (context, _) {
            final prefs =
                widget.controller.profile?.notificationPreferences ?? {};

            return ListView(
              padding: const EdgeInsets.all(AppDimensions.paddingLarge),
              children: [
                Text(
                  context.pick('Alert Channels', 'নোটিফিকেশনের মাধ্যম'),
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 10),
                AppCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                  child: Column(
                    children: [
                      _buildToggleTile(
                        context: context,
                        title: context.pick(
                          'Push Notifications',
                          'পুশ নোটিফিকেশন',
                        ),
                        subtitle: context.pick(
                          'Heads-up alerts on your device screen',
                          'ফোনের স্ক্রিনে সরাসরি জানানো হবে',
                        ),
                        keyName: 'push_enabled',
                        prefs: prefs,
                      ),
                      Divider(color: tokens.subtleBorder, height: 1),
                      _buildToggleTile(
                        context: context,
                        title: context.pick('SMS Text Alerts', 'এসএমএস'),
                        subtitle: context.pick(
                          'Verification codes and critical arrival updates',
                          'যাচাইকরণ কোড ও পৌঁছানোর জরুরি খবর',
                        ),
                        keyName: 'sms_enabled',
                        prefs: prefs,
                      ),
                      Divider(color: tokens.subtleBorder, height: 1),
                      _buildToggleTile(
                        context: context,
                        title: context.pick(
                          'Email Invoices & Statements',
                          'ইমেইলে ইনভয়েস ও হিসাব',
                        ),
                        subtitle: context.pick(
                          'Payment receipts by email',
                          'পেমেন্টের রসিদ ইমেইলে পাবেন',
                        ),
                        keyName: 'email_enabled',
                        prefs: prefs,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                Text(
                  context.pick('Notification Categories', 'নোটিফিকেশনের ধরন'),
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 10),
                AppCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                  child: Column(
                    children: [
                      _buildToggleTile(
                        context: context,
                        title: context.pick(
                          'Urgent Dispatch & OTP Alerts',
                          'জরুরি কাজ ও কোডের নোটিফিকেশন',
                        ),
                        subtitle: context.pick(
                          'Audio chimes and real-time arrival countdowns',
                          'শব্দসহ জানানো এবং পৌঁছানোর সময় দেখানো',
                        ),
                        keyName: 'urgent_alerts',
                        prefs: prefs,
                      ),
                      Divider(color: tokens.subtleBorder, height: 1),
                      _buildToggleTile(
                        context: context,
                        title: context.pick(
                          'Birthday Greetings & Milestones',
                          'জন্মদিনের শুভেচ্ছা',
                        ),
                        subtitle: context.pick(
                          'Receive a celebratory wish on your birthday',
                          'জন্মদিনে শুভেচ্ছা বার্তা পাবেন',
                        ),
                        keyName: 'birthday_reminders',
                        prefs: prefs,
                      ),
                      Divider(color: tokens.subtleBorder, height: 1),
                      _buildToggleTile(
                        context: context,
                        title: context.pick(
                          'Platform Announcements & Tips',
                          'ঘোষণা ও পরামর্শ',
                        ),
                        subtitle: context.pick(
                          'Occasional seasonal maintenance & feature updates',
                          'মাঝে মাঝে রক্ষণাবেক্ষণ ও নতুন সুবিধার খবর',
                        ),
                        keyName: 'promotional',
                        prefs: prefs,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                Text(
                  context.pick(
                    'Sound, Chime & Haptic Controls',
                    'শব্দ ও ভাইব্রেশন',
                  ),
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 10),
                AppCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                  child: Column(
                    children: [
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          context.pick(
                            'Dispatch Bell Chime',
                            'কাজের ঘণ্টার শব্দ',
                          ),
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: colorScheme.onSurface,
                          ),
                        ),
                        subtitle: Text(
                          context.pick(
                            'Play custom SKAVIA sound on urgent alerts',
                            'জরুরি নোটিফিকেশনে SKAVIA-র নিজস্ব শব্দ বাজবে',
                          ),
                          style: TextStyle(
                            fontSize: 12,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                        value: soundPrefs.notificationSoundEnabled,
                        activeThumbColor: tokens.brandAccent,
                        onChanged: soundPrefs.setNotificationSound,
                      ),
                      Divider(color: tokens.subtleBorder, height: 1),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          context.pick(
                            'In-App Message Tone',
                            'অ্যাপের ভেতরে বার্তার শব্দ',
                          ),
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: colorScheme.onSurface,
                          ),
                        ),
                        subtitle: Text(
                          context.pick(
                            'Audio cue when receiving live chat replies',
                            'চ্যাটে উত্তর এলে শব্দ হবে',
                          ),
                          style: TextStyle(
                            fontSize: 12,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                        value: soundPrefs.messageSoundEnabled,
                        activeThumbColor: tokens.brandAccent,
                        onChanged: soundPrefs.setMessageSound,
                      ),
                      Divider(color: tokens.subtleBorder, height: 1),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          context.pick('Device Vibration', 'ফোনের ভাইব্রেশন'),
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: colorScheme.onSurface,
                          ),
                        ),
                        subtitle: Text(
                          context.pick(
                            'Vibrate pattern for incoming bookings & OTPs',
                            'নতুন বুকিং ও কোড এলে ভাইব্রেশন হবে',
                          ),
                          style: TextStyle(
                            fontSize: 12,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                        value: soundPrefs.vibrationEnabled,
                        activeThumbColor: tokens.brandAccent,
                        onChanged: soundPrefs.setVibrationEnabled,
                      ),
                      Divider(color: tokens.subtleBorder, height: 1),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          context.pick('Tactile Haptics', 'স্পর্শে মৃদু কম্পন'),
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: colorScheme.onSurface,
                          ),
                        ),
                        subtitle: Text(
                          context.pick(
                            'Subtle haptic tap feedback for interactions',
                            'বোতাম চাপলে হালকা কম্পন হবে',
                          ),
                          style: TextStyle(
                            fontSize: 12,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                        value: soundPrefs.hapticFeedbackEnabled,
                        activeThumbColor: tokens.brandAccent,
                        onChanged: soundPrefs.setHapticFeedback,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () async {
                        await NotificationService.instance
                            .previewNotificationSound(
                              soundType: NotificationSoundType.urgent,
                            );
                        if (context.mounted) {
                          UiFeedbackHelper.showInfo(
                            context,
                            context.pick(
                              'Urgent dispatch chime played.',
                              'জরুরি কাজের শব্দ বাজানো হয়েছে।',
                            ),
                          );
                        }
                      },
                      icon: const Icon(Icons.flash_on_rounded, size: 16),
                      label: Text(context.pick('Dispatch Chime', 'কাজের শব্দ')),
                    ),
                    OutlinedButton.icon(
                      onPressed: () async {
                        await NotificationService.instance
                            .previewNotificationSound(
                              soundType: NotificationSoundType.message,
                            );
                        if (context.mounted) {
                          UiFeedbackHelper.showInfo(
                            context,
                            context.pick(
                              'In-app message tone played.',
                              'বার্তার শব্দ বাজানো হয়েছে।',
                            ),
                          );
                        }
                      },
                      icon: const Icon(
                        Icons.chat_bubble_outline_rounded,
                        size: 16,
                      ),
                      label: Text(context.pick('Message Tone', 'বার্তার শব্দ')),
                    ),
                    OutlinedButton.icon(
                      onPressed: () async {
                        await NotificationService.instance
                            .previewNotificationSound(
                              soundType: NotificationSoundType.completed,
                            );
                        if (context.mounted) {
                          UiFeedbackHelper.showInfo(
                            context,
                            context.pick(
                              'Job completed chime played.',
                              'কাজ শেষের শব্দ বাজানো হয়েছে।',
                            ),
                          );
                        }
                      },
                      icon: const Icon(Icons.task_alt_rounded, size: 16),
                      label: Text(
                        context.pick('Success Chime', 'কাজ শেষের শব্দ'),
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: () async {
                        await NotificationService.instance
                            .previewNotificationSound(
                              soundType: NotificationSoundType.general,
                            );
                        if (context.mounted) {
                          UiFeedbackHelper.showInfo(
                            context,
                            context.pick(
                              'General notification chime played.',
                              'সাধারণ নোটিফিকেশনের শব্দ বাজানো হয়েছে।',
                            ),
                          );
                        }
                      },
                      icon: const Icon(
                        Icons.notifications_active_outlined,
                        size: 16,
                      ),
                      label: Text(context.pick('General Chime', 'সাধারণ শব্দ')),
                    ),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final opened = await NotificationService.instance
                            .openAppSettingsPage();
                        if (!opened && context.mounted) {
                          UiFeedbackHelper.showInfo(
                            context,
                            context.pick(
                              'Open OS Settings -> Apps -> SKAVIA -> Notifications.',
                              'ফোনের সেটিংস -> অ্যাপস -> SKAVIA -> নোটিফিকেশন খুলুন।',
                            ),
                          );
                        }
                      },
                      icon: const Icon(Icons.tune_rounded, size: 16),
                      label: Text(
                        context.pick('Device Settings', 'ফোনের সেটিংস'),
                      ),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildToggleTile({
    required BuildContext context,
    required String title,
    required String subtitle,
    required String keyName,
    required Map<String, dynamic> prefs,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    final tokens = context.skavia;
    final isEnabled = prefs[keyName] as bool? ?? (keyName != 'promotional');

    return ListTile(
      contentPadding: EdgeInsets.zero,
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
        style: TextStyle(fontSize: 12, color: colorScheme.onSurfaceVariant),
      ),
      trailing: SakugaToggle(
        value: isEnabled,
        activeColor: tokens.brandAccent,
        semanticLabel: title,
        onChanged: (val) {
          widget.controller.toggleNotificationPreference(keyName, val);
        },
      ),
      onTap: () {
        widget.controller.toggleNotificationPreference(keyName, !isEnabled);
      },
    );
  }
}
