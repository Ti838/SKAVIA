import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../core/extensions/context_extensions.dart';
import '../../core/network/network_connectivity_service.dart';
import '../../core/network/offline_sync_queue_manager.dart';
import '../../core/localization/bilingual_text.dart';

/// Interactive top banner displaying connectivity state and offline synchronization status.
class OfflineSyncBanner extends StatelessWidget {
  const OfflineSyncBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final isBn = context.isBengali;
    return StreamBuilder<NetworkQualityState>(
      stream: NetworkConnectivityService.instance.stateStream,
      initialData: NetworkConnectivityService.instance.currentState,
      builder: (context, snapshot) {
        final state = snapshot.data ?? NetworkQualityState.online;

        if (state == NetworkQualityState.online) {
          return const SizedBox.shrink();
        }

        Color bgColor;
        Color fgColor = Colors.white;
        IconData icon;
        String message;

        switch (state) {
          case NetworkQualityState.poorNetwork:
            bgColor = const Color(0xFFB45309); // High-contrast amber-700
            icon = Icons.network_check_rounded;
            message = isBn
                ? 'ধীর নেটওয়ার্ক — অফলাইন ড্রাফট চালু আছে'
                : 'Slow connection detected — offline drafts active';
            break;
          case NetworkQualityState.offline:
            final count = OfflineSyncQueueManager.instance.pendingCount;
            bgColor = const Color(0xFF1E293B);
            icon = Icons.cloud_off_rounded;
            message = count > 0
                ? context.pick(
                    'Offline mode — $count change${count > 1 ? 's' : ''} queued for sync',
                    'অফলাইন — $countটি পরিবর্তন সিঙ্কের অপেক্ষায়',
                  )
                : context.pick(
                    'You are currently offline',
                    'আপনি এখন অফলাইনে আছেন',
                  );
            break;
          case NetworkQualityState.syncing:
            bgColor = AppColors.primaryRoyal;
            icon = Icons.sync_rounded;
            message = isBn
                ? 'অফলাইন পরিবর্তনগুলো সিঙ্ক হচ্ছে...'
                : 'Syncing offline changes with cloud...';
            break;
          case NetworkQualityState.syncFailed:
            bgColor = AppColors.errorRed;
            icon = Icons.sync_problem_rounded;
            message = isBn
                ? 'সিঙ্ক ব্যর্থ হয়েছে — আবার চেষ্টা করতে ট্যাপ করুন'
                : 'Sync failed — tap to retry';
            break;
          case NetworkQualityState.online:
            return const SizedBox.shrink();
        }

        return Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          color: bgColor,
          child: Row(
            children: [
              Icon(icon, color: fgColor, size: 16),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  message,
                  style: TextStyle(
                    color: fgColor,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (state == NetworkQualityState.syncFailed)
                InkWell(
                  onTap: () => OfflineSyncQueueManager.instance.processQueue(),
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    child: Text(
                      isBn ? 'আবার চেষ্টা' : 'RETRY',
                      style: TextStyle(
                        color: fgColor,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        decoration: TextDecoration.underline,
                        decorationColor: fgColor,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
