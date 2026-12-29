import 'package:flutter/material.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../app/theme/app_dimensions.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../shared/motion/sakuga_toggle.dart';
import '../../../../shared/widgets/skavia_badge.dart';
import 'worker_incoming_requests_list.dart';
import '../../../../core/localization/bilingual_text.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/brand_surface.dart';
import '../../../customer/presentation/widgets/home_quick_actions.dart';
import '../../../customer/presentation/widgets/post_composer_sheet.dart';

export 'worker_incoming_requests_list.dart';
export 'worker_stat_cards.dart';
export 'worker_weekly_schedule_selector.dart';

/// Role-specific Worker Dashboard View.
/// Strictly reflects real DB availability, earnings, active job, KYC state,
/// and incoming requests with zero fabricated metrics.
class WorkerDashboardView extends StatefulWidget {
  /// Shown at the top of the branded area.
  final Widget? topBar;
  final double workerEarnings;
  final int workerCompletedJobs;
  final double workerRating;
  final bool isWorkerAvailable;
  final String locationZone;
  final List<Map<String, dynamic>> liveJobRequests;
  final ValueChanged<bool> onToggleAvailability;
  final String verificationStatus;
  final Map<String, dynamic>? activeJob;

  const WorkerDashboardView({
    super.key,
    this.topBar,
    required this.workerEarnings,
    required this.workerCompletedJobs,
    required this.workerRating,
    required this.isWorkerAvailable,
    required this.locationZone,
    required this.liveJobRequests,
    required this.onToggleAvailability,
    this.verificationStatus = 'Unverified',
    this.activeJob,
  });

  @override
  State<WorkerDashboardView> createState() => _WorkerDashboardViewState();
}

class _WorkerDashboardViewState extends State<WorkerDashboardView> {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = context.skavia;
    final l10n = context.l10n;
    final isBn = context.isBengali;
    final normVerif = widget.verificationStatus.trim().toLowerCase();

    final String verifTitle;
    final String verifSubtitle;
    final SkaviaBadgeTone verifTone;
    if (normVerif == 'verified') {
      verifTitle = l10n.workerVerifiedTitle;
      verifSubtitle = l10n.workerVerifiedDesc;
      verifTone = SkaviaBadgeTone.verified;
    } else if (normVerif == 'pending') {
      verifTitle = l10n.workerPendingTitle;
      verifSubtitle = l10n.workerPendingDesc;
      verifTone = SkaviaBadgeTone.warning;
    } else if (normVerif == 'rejected') {
      verifTitle = l10n.workerRejectedTitle;
      verifSubtitle = l10n.workerRejectedDesc;
      verifTone = SkaviaBadgeTone.error;
    } else {
      verifTitle = l10n.workerVerificationTitle;
      verifSubtitle = l10n.workerVerificationDesc;
      verifTone = SkaviaBadgeTone.primary;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BrandSurface(
          borderRadius: const BorderRadius.vertical(
            bottom: Radius.circular(28),
          ),
          ribbonWidth: 330,
          ribbonTop: -40,
          ribbonRight: -90,
          child: ReadableWidth(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [?widget.topBar, _buildEarnings(context)],
            ),
          ),
        ),
        ReadableWidth(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. Online / Offline Availability Card
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: widget.isWorkerAvailable
                        ? tokens.softMintBg
                        : tokens.cardBg,
                    borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
                    border: Border.all(
                      color: widget.isWorkerAvailable
                          ? tokens.tealAccent.withValues(alpha: 0.45)
                          : tokens.border,
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: widget.isWorkerAvailable
                              ? tokens.tealAccent
                              : tokens.mutedText,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.isWorkerAvailable
                                  ? l10n.workerAvailableIn(widget.locationZone)
                                  : l10n.workerCurrentlyOffline,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleSmall?.copyWith(
                                color: colorScheme.onSurface,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            InkWell(
                              onTap: () => Navigator.pushNamed(
                                context,
                                AppRoutes.availabilityCalendar,
                              ),
                              child: Text(
                                '${l10n.workerManageSchedule} →',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: colorScheme.primary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      SakugaToggle(
                        value: widget.isWorkerAvailable,
                        activeColor: tokens.tealAccent,
                        semanticLabel: context.pick(
                          'Worker availability status',
                          'কর্মী কাজে আছেন কি না',
                        ),
                        onChanged: widget.onToggleAvailability,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // 2. Active Assigned Job Card (lets worker resume accepted/in-progress jobs anytime)
                if (widget.activeJob != null) ...[
                  _buildActiveJobCard(context, widget.activeJob!, isBn),
                  const SizedBox(height: 16),
                ],

                HomeActionGrid(
                  actions: [
                    HomeAction(
                      Icons.work_rounded,
                      context.pick('My jobs', 'আমার কাজ'),
                      () => Navigator.pushNamed(context, AppRoutes.myJobs),
                    ),
                    HomeAction(
                      Icons.travel_explore_rounded,
                      context.pick('Find jobs', 'কাজ খুঁজুন'),
                      () => Navigator.pushNamed(context, AppRoutes.liveJobFeed),
                    ),
                    HomeAction(
                      Icons.campaign_rounded,
                      context.pick('Post service', 'কাজের পোস্ট'),
                      () => PostComposerSheet.show(
                        context,
                        initialPostType: 'Professional Update',
                      ),
                    ),
                    HomeAction(
                      Icons.calendar_month_rounded,
                      context.pick('My hours', 'কাজের সময়'),
                      () => Navigator.pushNamed(
                        context,
                        AppRoutes.availabilityCalendar,
                      ),
                    ),
                    HomeAction(
                      Icons.photo_library_rounded,
                      context.pick('Work samples', 'কাজের নমুনা'),
                      () => Navigator.pushNamed(
                        context,
                        AppRoutes.portfolioManagement,
                      ),
                    ),
                    HomeAction(
                      Icons.star_rounded,
                      context.pick('My ratings', 'আমার রেটিং'),
                      () => Navigator.pushNamed(
                        context,
                        AppRoutes.workerReputation,
                      ),
                    ),
                    HomeAction(
                      Icons.receipt_long_rounded,
                      context.pick('Payments', 'পেমেন্ট'),
                      () => Navigator.pushNamed(
                        context,
                        AppRoutes.transactionHistory,
                      ),
                    ),
                    HomeAction(
                      Icons.auto_awesome_rounded,
                      context.pick('Ask AI', 'AI-কে বলুন'),
                      () => Navigator.pushNamed(
                        context,
                        AppRoutes.skaviaAi,
                        arguments: {
                          'appContext': 'worker',
                          'workflowHint': 'worker_job_matching',
                        },
                      ),
                    ),
                    HomeAction(
                      Icons.support_agent_rounded,
                      context.pick('Get help', 'সাহায্য'),
                      () => Navigator.pushNamed(context, AppRoutes.supportFaq),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // 4. Honest KYC & Worker Profile Card
                Material(
                  color: tokens.cardBg,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
                    side: BorderSide(color: tokens.border),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => Navigator.pushNamed(
                      context,
                      AppRoutes.workerProfile,
                      arguments: {'isEdit': true},
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: colorScheme.tertiaryContainer,
                              borderRadius: BorderRadius.circular(
                                AppDimensions.radiusMd,
                              ),
                            ),
                            child: Icon(
                              Icons.verified_user_outlined,
                              color: colorScheme.onTertiaryContainer,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 4,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    Text(
                                      verifTitle,
                                      style: theme.textTheme.titleSmall
                                          ?.copyWith(
                                            color: colorScheme.onSurface,
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                    SkaviaBadge(
                                      label: context.localized(
                                        widget.verificationStatus,
                                      ),
                                      tone: verifTone,
                                      compact: true,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  verifSubtitle,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: tokens.secondaryText,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(
                            Icons.chevron_right_rounded,
                            color: tokens.mutedText,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 20),

                // 5. Incoming Job Requests
                WorkerIncomingRequestsList(
                  liveJobRequests: widget.liveJobRequests,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// Earnings, finished jobs and rating on the branded area.
  Widget _buildEarnings(BuildContext context) {
    final rating = widget.workerRating > 0
        ? Formatters.localizeDigits(widget.workerRating.toStringAsFixed(1))
        : context.pick('New', 'নতুন');
    Widget stat(IconData icon, String value, String label) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 18, color: AppColors.mint),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            '$value $label',
            style: context.textTheme.bodyMedium?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );

    return Padding(
      padding: EdgeInsets.fromLTRB(16, widget.topBar == null ? 20 : 8, 16, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.pick('Total earned', 'মোট আয়'),
            style: context.textTheme.bodyMedium?.copyWith(color: Colors.white),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              Formatters.formatCurrency(widget.workerEarnings),
              style: context.textTheme.displaySmall?.copyWith(
                fontSize: 40,
                height: 1.2,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 18,
            runSpacing: 6,
            children: [
              stat(
                Icons.check_circle_rounded,
                Formatters.localizeDigits('${widget.workerCompletedJobs}'),
                context.pick('jobs done', 'টি কাজ শেষ'),
              ),
              stat(
                Icons.star_rounded,
                rating,
                widget.workerRating > 0 ? context.pick('rating', 'রেটিং') : '',
              ),
            ],
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: () =>
                Navigator.pushNamed(context, AppRoutes.workerEarnings),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.mint,
              foregroundColor: AppColors.ink,
              minimumSize: const Size(0, 48),
            ),
            icon: const Icon(Icons.account_balance_wallet_rounded, size: 20),
            label: Text(
              context.pick('Earnings and withdraw', 'আয় ও টাকা উত্তোলন'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActiveJobCard(
    BuildContext context,
    Map<String, dynamic> job,
    bool isBn,
  ) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = context.skavia;
    final reqId = job['service_request_id']?.toString() ?? '';
    final rawNotes = (job['service_notes']?.toString() ?? '')
        .replaceFirst(RegExp(r'^\s*Addr:\s*', caseSensitive: false), '')
        .replaceAll(RegExp(r'\s*\|\s*Notes:\s*', caseSensitive: false), ' · ')
        .trim();
    final rawTitle = job['title']?.toString().trim() ?? '';
    final title = rawTitle.isNotEmpty
        ? rawTitle
        : (rawNotes.isNotEmpty
              ? rawNotes
              : context.pick('Active Job', 'চলমান কাজ'));
    final clientName =
        job['client_name']?.toString().trim().isNotEmpty == true
        ? job['client_name']!.toString().trim()
        : context.pick('Client', 'গ্রাহক');
    final location = (job['location']?.toString() ?? '').trim();
    final status = job['status']?.toString() ?? 'Accepted';
    final price = (job['agreed_price'] as num?)?.toDouble() ?? 0.0;
    final notes = rawNotes;

    return Material(
      color: colorScheme.primaryContainer.withValues(alpha: 0.55),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
        side: BorderSide(color: colorScheme.primary.withValues(alpha: 0.35)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.pushNamed(
          context,
          AppRoutes.activeJob,
          arguments: {
            'requestId': reqId,
            'clientId': job['client_id']?.toString(),
            'clientName': clientName,
            'jobTitle': title,
            'location': location,
            'agreedPrice': price,
            'expectedOtp': '',
            'scheduledTime': job['scheduled_at']?.toString() ?? '',
            'serviceNotes': notes,
            'clientPhone': job['client_phone']?.toString(),
            'initialStatus': status,
          },
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Icon(
                Icons.play_circle_outline_rounded,
                color: colorScheme.primary,
                size: 28,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SkaviaBadge(
                      label: context.l10n.workerActiveJobBadge(status),
                      tone: SkaviaBadgeTone.primary,
                      compact: true,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: colorScheme.onSurface,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      location.isNotEmpty
                          ? '$clientName · $location'
                          : clientName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: tokens.secondaryText,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: colorScheme.primary),
            ],
          ),
        ),
      ),
    );
  }
}
