import '../../data/notification_link.dart';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../app/theme/app_dimensions.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../shared/widgets/app_app_bar.dart';
import '../controllers/notification_center_controller.dart';
import '../../../customer/data/repositories/booking_history_repository.dart';
import '../../data/models/app_notification_model.dart';
import '../../../../core/localization/bilingual_text.dart';
import '../../../../core/utils/formatters.dart';

class NotificationCenterScreen extends StatefulWidget {
  const NotificationCenterScreen({super.key});

  @override
  State<NotificationCenterScreen> createState() =>
      _NotificationCenterScreenState();
}

class _NotificationCenterScreenState extends State<NotificationCenterScreen> {
  final _controller = NotificationCenterController.instance;
  String _selectedFilter = 'All';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _controller.syncFromBackend();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final tokens = context.skavia;
    final l10n = context.l10n;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final all = _controller.notifications;
        final filtered = all.where((n) {
          if (_selectedFilter == 'Unread') return !n.isRead;
          if (_selectedFilter == 'Bookings') {
            return n.category == 'booking' || n.category == 'urgent';
          }
          if (_selectedFilter == 'Updates') {
            return n.category == 'app_update' ||
                n.category == 'system' ||
                n.actionRoute == AppRoutes.appUpdate;
          }
          if (_selectedFilter == 'Gifts & Profile') {
            return n.category == 'birthday' || n.category == 'profile';
          }
          return true;
        }).toList();

        return Scaffold(
          backgroundColor: Theme.of(context).scaffoldBackgroundColor,
          appBar: AppAppBar(
            title: l10n.notificationsTitle,
            actions: [
              if (_controller.unreadCount > 0)
                IconButton(
                  icon: Icon(Icons.done_all_rounded, color: tokens.brandAccent),
                  tooltip: l10n.notificationsMarkAllRead,
                  onPressed: () => _controller.markAllAsRead(),
                ),
              if (all.isNotEmpty)
                IconButton(
                  icon: Icon(
                    Icons.delete_sweep_outlined,
                    color: tokens.brandAccent,
                  ),
                  tooltip: context.isBengali
                      ? 'সব মুছে ফেলুন'
                      : 'Clear All Notifications',
                  onPressed: () => _showClearAllConfirm(context),
                ),
            ],
          ),
          body: SafeArea(
            child: Column(
              children: [
                // Filter pills bar
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  child: Row(
                    children:
                        [
                          'All',
                          'Unread',
                          'Bookings',
                          'Updates',
                          'Gifts & Profile',
                        ].map((filter) {
                          final isSelected = _selectedFilter == filter;
                          int? count;
                          if (filter == 'Unread') {
                            count = _controller.unreadCount;
                          }
                          final label = count != null && count > 0
                              ? '${context.localized(filter)} ($count)'
                              : context.localized(filter);

                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: Material(
                              color: Colors.transparent,
                              child: InkWell(
                                onTap: () =>
                                    setState(() => _selectedFilter = filter),
                                borderRadius: BorderRadius.circular(14),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? tokens.brandAccent
                                        : tokens.cardBg,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: isSelected
                                          ? tokens.brandAccent
                                          : tokens.border,
                                    ),
                                  ),
                                  child: Text(
                                    label,
                                    style: TextStyle(
                                      color: isSelected
                                          ? tokens.onBrandAccent
                                          : colorScheme.onSurfaceVariant,
                                      fontWeight: isSelected
                                          ? FontWeight.w700
                                          : FontWeight.w600,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                  ),
                ),
                Divider(height: 1, color: tokens.border),

                Expanded(
                  child: _controller.isLoading && all.isEmpty
                      ? const Center(child: CircularProgressIndicator())
                      : RefreshIndicator(
                          onRefresh: () => _controller.syncFromBackend(),
                          child: filtered.isEmpty
                              ? LayoutBuilder(
                                  builder: (context, constraints) => SingleChildScrollView(
                                    physics:
                                        const AlwaysScrollableScrollPhysics(),
                                    padding: const EdgeInsets.all(24),
                                    child: ConstrainedBox(
                                      constraints: BoxConstraints(
                                        minHeight: (constraints.maxHeight - 48)
                                            .clamp(0.0, double.infinity),
                                      ),
                                      child: Center(
                                        child: Column(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            Icon(
                                              Icons.notifications_off_outlined,
                                              size: 56,
                                              color: tokens.mutedText,
                                            ),
                                            const SizedBox(height: 12),
                                            Text(
                                              _selectedFilter == 'All'
                                                  ? l10n.notificationsEmptyTitle
                                                  : context.pick(
                                                      'No $_selectedFilter Notifications',
                                                      'এই ধরনের কোনো নোটিফিকেশন নেই',
                                                    ),
                                              textAlign: TextAlign.center,
                                              style: TextStyle(
                                                fontSize: 16,
                                                fontWeight: FontWeight.w700,
                                                color: colorScheme.onSurface,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              _selectedFilter == 'All'
                                                  ? l10n.notificationsEmptySubtitle
                                                  : l10n.notificationsFilteredEmpty,
                                              textAlign: TextAlign.center,
                                              style: TextStyle(
                                                fontSize: 13,
                                                color: colorScheme
                                                    .onSurfaceVariant,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                )
                              : ListView.separated(
                                  physics:
                                      const AlwaysScrollableScrollPhysics(),
                                  padding: const EdgeInsets.all(
                                    AppDimensions.paddingMedium,
                                  ),
                                  itemCount: filtered.length,
                                  separatorBuilder: (_, _) =>
                                      const SizedBox(height: 8),
                                  itemBuilder: (context, index) {
                                    final notif = filtered[index];
                                    return _buildNotificationCard(
                                      context,
                                      notif,
                                      colorScheme,
                                      tokens,
                                    );
                                  },
                                ),
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _open(AppNotificationModel notif) async {
    _controller.markAsRead(notif.id);
    var route = NotificationLink.routeFor(notif.category, notif.actionRoute);
    if (route == null && notif.category == 'booking') {
      final id = notif.metadata['referenceId']?.toString() ?? '';
      final asWorker = await const BookingHistoryRepository().isWorkerOf(id);
      route = asWorker ? AppRoutes.myJobs : AppRoutes.myBookings;
    }
    if (route == null || !mounted) return;
    final projectId = notif.category == 'project'
        ? notif.metadata['referenceId']?.toString()
        : null;
    await Navigator.pushNamed(
      context,
      route,
      arguments: projectId != null
          ? <String, dynamic>{'projectId': projectId}
          : (notif.metadata.isNotEmpty ? notif.metadata : null),
    );
  }

  Widget _buildNotificationCard(
    BuildContext context,
    AppNotificationModel notif,
    ColorScheme colorScheme,
    dynamic tokens,
  ) {
    IconData icon = Icons.notifications_rounded;
    Color iconColor = tokens.brandAccent as Color;

    switch (notif.category) {
      case 'birthday':
        icon = Icons.cake_rounded;
        iconColor = Colors.pinkAccent;
        break;
      case 'profile':
        icon = Icons.person_pin_rounded;
        iconColor = tokens.brandAccent as Color;
        break;
      case 'urgent':
        icon = Icons.warning_rounded;
        iconColor = tokens.error as Color;
        break;
      case 'booking':
        icon = Icons.handyman_rounded;
        iconColor = tokens.success as Color;
        break;
      case 'payment':
        icon = Icons.payments_outlined;
        iconColor = tokens.success as Color;
        break;
      case 'security':
        icon = Icons.security_rounded;
        iconColor = tokens.warning as Color;
        break;
      case 'app_update':
      case 'system':
        icon = Icons.system_update_rounded;
        iconColor = tokens.brandAccent as Color;
        break;
    }

    return Dismissible(
      key: Key(notif.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        decoration: BoxDecoration(
          color: (tokens.error as Color),
          borderRadius: BorderRadius.circular(14),
        ),
        child: const Icon(Icons.delete_outline, color: Colors.white),
      ),
      onDismissed: (_) => _controller.dismiss(notif.id),
      child: InkWell(
        onTap: () => _open(notif),
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: notif.isRead ? tokens.cardBg : tokens.softBlueBg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: notif.isRead ? tokens.border : tokens.brandAccent,
              width: notif.isRead ? 1 : 1.2,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: iconColor, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            notif.title,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: notif.isRead
                                  ? FontWeight.w600
                                  : FontWeight.w800,
                              color: colorScheme.onSurface,
                            ),
                          ),
                        ),
                        if (!notif.isRead) ...[
                          const SizedBox(width: 8),
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: tokens.brandAccent,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ],
                        const SizedBox(width: 8),
                        IconButton(
                          icon: Icon(
                            Icons.close_rounded,
                            size: 16,
                            color: tokens.mutedText,
                          ),
                          tooltip: context.isBengali ? 'মুছে ফেলুন' : 'Delete',
                          onPressed: () =>
                              _controller.deleteNotification(notif.id),
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      notif.body,
                      style: TextStyle(
                        fontSize: 12,
                        color: colorScheme.onSurfaceVariant,
                        height: 1.3,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      Formatters.localizeDate(
                        DateFormat('dd MMM, hh:mm a').format(notif.createdAt),
                      ),
                      style: TextStyle(fontSize: 10, color: tokens.mutedText),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showClearAllConfirm(BuildContext context) {
    final isBn = context.isBengali;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          isBn ? 'সব নোটিফিকেশন মুছবেন?' : 'Clear All Notifications?',
        ),
        content: Text(
          isBn
              ? 'আপনার সমস্ত সংরক্ষিত নোটিফিকেশন স্থায়ীভাবে মুছে ফেলা হবে।'
              : 'All your notification history will be permanently deleted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(isBn ? 'বাতিল' : 'Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: context.skavia.error,
            ),
            onPressed: () {
              Navigator.pop(ctx);
              _controller.deleteAll();
            },
            child: Text(isBn ? 'সব মুছুন' : 'Clear All'),
          ),
        ],
      ),
    );
  }
}
