import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_dimensions.dart';
import '../../app/theme/app_typography.dart';
import '../../shared/motion/sakuga_toast.dart';
import '../localization/bilingual_text.dart';

/// Centralized UI feedback helper for Sakuga spring toasts, snackbars, and alert dialogs.
abstract class UiFeedbackHelper {
  static void showSuccess(
    BuildContext context,
    String message, {
    Duration duration = const Duration(seconds: 3),
  }) {
    if (Overlay.maybeOf(context, rootOverlay: true) != null) {
      SakugaToast.show(
        context,
        message: message,
        tone: SakugaToastTone.success,
        duration: duration,
      );
      return;
    }
    _showSnackBar(
      context,
      message,
      backgroundColor: AppColors.successGreen,
      icon: Icons.check_circle_rounded,
      duration: duration,
    );
  }

  static void showError(
    BuildContext context,
    String message, {
    Duration duration = const Duration(seconds: 4),
  }) {
    if (Overlay.maybeOf(context, rootOverlay: true) != null) {
      SakugaToast.show(
        context,
        message: message,
        tone: SakugaToastTone.error,
        duration: duration,
      );
      return;
    }
    _showSnackBar(
      context,
      message,
      backgroundColor: AppColors.errorRed,
      icon: Icons.error_outline_rounded,
      duration: duration,
    );
  }

  static void showInfo(
    BuildContext context,
    String message, {
    Duration duration = const Duration(seconds: 3),
  }) {
    if (Overlay.maybeOf(context, rootOverlay: true) != null) {
      SakugaToast.show(
        context,
        message: message,
        tone: SakugaToastTone.info,
        duration: duration,
      );
      return;
    }
    _showSnackBar(
      context,
      message,
      backgroundColor: AppColors.primarySky,
      icon: Icons.info_outline_rounded,
      duration: duration,
    );
  }

  static void _showSnackBar(
    BuildContext context,
    String message, {
    required Color backgroundColor,
    required IconData icon,
    required Duration duration,
  }) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: backgroundColor,
        behavior: SnackBarBehavior.floating,
        duration: duration,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppDimensions.radiusMedium),
        ),
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        content: Row(
          children: [
            Icon(icon, color: Colors.white, size: 20),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                  fontSize: 13.5,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static Future<bool> confirmAction(
    BuildContext context, {
    required String title,
    required String message,
    String confirmLabel = 'Confirm',
    String cancelLabel = 'Cancel',
    bool isDestructive = false,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppDimensions.radiusLarge),
        ),
        title: Text(
          title,
          style: AppTypography.titleMedium.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Text(message, style: AppTypography.bodyMedium),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(
              localizedText(cancelLabel),
              style: const TextStyle(color: AppColors.textMedium),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: isDestructive
                  ? AppColors.errorRed
                  : AppColors.primaryRoyal,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: Text(localizedText(confirmLabel)),
          ),
        ],
      ),
    );
    return result ?? false;
  }
}
