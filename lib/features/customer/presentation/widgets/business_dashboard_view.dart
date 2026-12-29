import 'package:flutter/material.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../app/theme/app_dimensions.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/supabase_guard.dart';
import '../../../../core/utils/ui_feedback_helper.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/skavia_badge.dart';
import '../../../navigation/data/repositories/dashboard_repository.dart';
import '../../../team_project/presentation/widgets/create_project_dialog.dart';
import '../../../../core/localization/bilingual_text.dart';
import 'home_quick_actions.dart';
import '../../../organization/presentation/widgets/organization_profile_sheet.dart';

/// Role-specific operational dashboard for Business Client & Organization workspaces.
/// Strictly renders real Supabase project & requirement counts with honest empty states.
class BusinessDashboardView extends StatelessWidget {
  final DashboardBusinessStats stats;
  final String currentLocationZone;
  final VoidCallback onSelectServicesTab;
  final VoidCallback onOpenProjectsTab;

  const BusinessDashboardView({
    super.key,
    required this.stats,
    required this.currentLocationZone,
    required this.onSelectServicesTab,
    required this.onOpenProjectsTab,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = context.skavia;
    final l10n = context.l10n;
    final isBn = context.isBengali;
    final isOrg = stats.customerType.toLowerCase().contains('org');
    final displayTitle =
        (stats.companyName != null && stats.companyName!.trim().isNotEmpty)
        ? stats.companyName!.trim()
        : (isOrg
              ? l10n.organizationWorkspaceTitle
              : l10n.businessWorkspaceTitle);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: tokens.cardBg,
            borderRadius: BorderRadius.circular(24),
            boxShadow: context.isDarkMode ? null : brandCardShadow,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SkaviaBadge(
                label: isOrg
                    ? l10n.roleOrganization
                    : l10n.roleBusinessClient,
                tone: isOrg
                    ? SkaviaBadgeTone.primary
                    : SkaviaBadgeTone.verified,
                icon: isOrg
                    ? Icons.apartment_rounded
                    : Icons.business_center_rounded,
                compact: true,
              ),
              const SizedBox(height: 10),
              Text(
                displayTitle,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                isOrg
                    ? l10n.organizationManagedNote
                    : l10n.businessManagedNote,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: tokens.secondaryText,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _figure(
                      context,
                      label: !isBn && stats.activeProjectsCount == 1
                          ? 'Active Project'
                          : l10n.businessActiveProjects,
                      value: stats.activeProjectsCount,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: _figure(
                      context,
                      label: !isBn && stats.openRequirementsCount == 1
                          ? 'Open Requirement'
                          : l10n.businessOpenRequirements,
                      value: stats.openRequirementsCount,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: AppButton(
                  text: isOrg
                      ? l10n.organizationRequestSolution
                      : l10n.businessRequestSolution,
                  onPressed: () =>
                      Navigator.pushNamed(context, AppRoutes.postRequirement),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: AppButton(
                  text: l10n.companyDeskAction,
                  icon: const Icon(Icons.support_agent_rounded, size: 18),
                  variant: AppButtonVariant.outline,
                  onPressed: () => _openCompanyDeskChat(context),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        HomeActionGrid(
          actions: [
            HomeAction(
              Icons.create_new_folder_rounded,
              l10n.businessActionNewProject,
              () => CreateProjectDialog.show(context),
            ),
            HomeAction(
              Icons.folder_rounded,
              l10n.businessActionProjects,
              onOpenProjectsTab,
            ),
            HomeAction(
              Icons.groups_rounded,
              l10n.businessActionFindTeam,
              () => Navigator.pushNamed(context, AppRoutes.teamDiscovery),
            ),
            HomeAction(
              Icons.grid_view_rounded,
              l10n.businessActionServices,
              onSelectServicesTab,
            ),
            HomeAction(
              Icons.event_note_rounded,
              l10n.businessActionBookings,
              () => Navigator.pushNamed(context, AppRoutes.myBookings),
            ),
            HomeAction(
              Icons.receipt_long_rounded,
              l10n.businessActionPayments,
              () => Navigator.pushNamed(context, AppRoutes.transactionHistory),
            ),
            HomeAction(
              Icons.auto_awesome_rounded,
              l10n.businessActionPlanAi,
              () => Navigator.pushNamed(
                context,
                AppRoutes.skaviaAi,
                arguments: {
                  'appContext': isOrg ? 'organization' : 'business',
                  'workflowHint': isOrg
                      ? 'organization_project_planning'
                      : 'business_project_planning',
                },
              ),
            ),
            if (isOrg)
              HomeAction(
                Icons.apartment_rounded,
                l10n.businessActionOrganization,
                () => OrganizationProfileSheet.show(
                  context,
                  initialCompanyName: stats.companyName,
                ),
              ),
            HomeAction(
              Icons.support_agent_rounded,
              l10n.businessActionHelp,
              () => _openCompanyDeskChat(context),
            ),
          ],
        ),
        const SizedBox(height: 20),

        // Active Assignments / Projects Overview
        Row(
          children: [
            Expanded(
              child: Text(
                isBn ? 'সক্রিয় প্রজেক্ট ও অ্যাসাইনমেন্ট' : 'Active Projects',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: colorScheme.onSurface,
                ),
              ),
            ),
            TextButton(
              onPressed: onOpenProjectsTab,
              child: Text(isBn ? 'সব দেখুন' : 'See all'),
            ),
          ],
        ),
        const SizedBox(height: 8),

        if (stats.projects.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: tokens.cardBg,
              borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
              border: Border.all(color: tokens.border),
            ),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: colorScheme.secondaryContainer,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.folder_outlined,
                    size: 28,
                    color: colorScheme.onSecondaryContainer,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  l10n.businessNoProjectsTitle,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: colorScheme.onSurface,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  l10n.businessNoProjectsSubtitle,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: tokens.secondaryText,
                  ),
                ),
                if (stats.projects.isEmpty) ...[
                  const SizedBox(height: 12),
                  ElevatedButton.icon(
                    onPressed: () => CreateProjectDialog.show(context),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: Text(
                      isBn ? 'প্রথম প্রজেক্ট তৈরি করুন' : 'Create Project',
                    ),
                  ),
                ],
              ],
            ),
          )
        else
          ...stats.projects.map((p) {
            final title =
                p['title']?.toString() ??
                context.pick('Untitled Project', 'নামহীন প্রজেক্ট');
            final status = p['status']?.toString() ?? 'Active';
            final budget = (p['total_budget'] as num?)?.toDouble() ?? 0.0;
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Material(
                color: tokens.cardBg,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
                  side: BorderSide(color: tokens.border),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => Navigator.pushNamed(
                    context,
                    AppRoutes.projectDashboard,
                    arguments: {
                      'projectId': p['project_id']?.toString(),
                      'projectTitle': title,
                    },
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: colorScheme.secondaryContainer,
                            borderRadius: BorderRadius.circular(
                              AppDimensions.radiusMd,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Icon(
                            Icons.folder_outlined,
                            color: colorScheme.onSecondaryContainer,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.titleSmall?.copyWith(
                                  color: colorScheme.onSurface,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  SkaviaBadge(
                                    label: status,
                                    tone: status == 'Completed'
                                        ? SkaviaBadgeTone.success
                                        : SkaviaBadgeTone.violet,
                                    compact: true,
                                  ),
                                  if (budget > 0) ...[
                                    const SizedBox(width: 8),
                                    Text(
                                      Formatters.formatCurrency(budget),
                                      style: theme.textTheme.labelMedium
                                          ?.copyWith(
                                            fontFeatures:
                                                AppTypography.tabularFigures,
                                            color: tokens.secondaryText,
                                          ),
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.chevron_right_rounded,
                          color: tokens.mutedText,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }),
      ],
    );
  }

  Future<void> _openCompanyDeskChat(BuildContext context) async {
    final client = tryGetSupabaseClient();
    if (client == null) {
      UiFeedbackHelper.showError(
        context,
        context.pick(
          'Internet connection required to chat with SKAVIA Company.',
          'SKAVIA কোম্পানির সাথে চ্যাট করতে ইন্টারনেট সংযোগ প্রয়োজন।',
        ),
      );
      return;
    }
    try {
      final res = await client.rpc('open_company_desk_conversation');
      if (!context.mounted) return;
      if (res is Map && res['success'] == true) {
        final convId = res['conversation_id']?.toString() ?? '';
        final companyUid = res['company_user_id']?.toString() ?? '';
        final companyName =
            res['company_name']?.toString() ?? 'SKAVIA Company Desk';
        if (convId.isNotEmpty) {
          await Navigator.pushNamed(
            context,
            AppRoutes.chatRoom,
            arguments: {
              'conversationId': convId,
              'otherParticipantName': companyName,
              'otherParticipantAvatar': '',
              'otherParticipantId': companyUid,
              'isCompanyDesk': true,
            },
          );
          return;
        }
      }
      final err = (res is Map ? res['error']?.toString() : null) ?? '';
      UiFeedbackHelper.showError(
        context,
        err.isNotEmpty
            ? err
            : context.pick(
                'Could not open SKAVIA Company Desk chat right now.',
                'এই মুহূর্তে SKAVIA কোম্পানি ডেস্ক চ্যাট খোলা যায়নি।',
              ),
      );
    } catch (_) {
      if (!context.mounted) return;
      UiFeedbackHelper.showError(
        context,
        context.pick(
          'Could not open SKAVIA Company Desk chat right now.',
          'এই মুহূর্তে SKAVIA কোম্পানি ডেস্ক চ্যাট খোলা যায়নি।',
        ),
      );
    }
  }

  /// A large number with what it counts underneath.
  Widget _figure(
    BuildContext context, {
    required String label,
    required int value,
  }) {
    final isBn = context.isBengali;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          isBn ? Formatters.toBengaliDigits(value) : '$value',
          style: context.textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.w800,
            height: 1.1,
            fontFeatures: AppTypography.tabularFigures,
            color: context.skavia.brandAccent,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: context.textTheme.bodySmall?.copyWith(
            fontSize: 13,
            color: context.skavia.secondaryText,
          ),
        ),
      ],
    );
  }
}
