import 'package:flutter/material.dart';

import '../../../../app/theme/app_dimensions.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/localization/bilingual_text.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../../../shared/widgets/skavia_badge.dart';
import '../../data/datasources/organization_remote_datasource.dart';

/// Modular Organization Members, Invitations & Role Management panel.
/// Server RPCs enforce all authorization; UI reflects permitted actions only.
class OrganizationMembersPanel extends StatefulWidget {
  final OrganizationProfileRecord? org;
  final String? currentUserId;
  final bool isOwner;
  final bool isAdminOrOwner;
  final List<OrganizationInvitationRecord> outgoingInvitations;
  final List<OrganizationInvitationRecord> incomingInvitations;
  final OrganizationRemoteDataSource dataSource;
  final VoidCallback onRefresh;

  const OrganizationMembersPanel({
    super.key,
    required this.org,
    required this.currentUserId,
    required this.isOwner,
    required this.isAdminOrOwner,
    required this.outgoingInvitations,
    required this.incomingInvitations,
    required this.dataSource,
    required this.onRefresh,
  });

  @override
  State<OrganizationMembersPanel> createState() =>
      _OrganizationMembersPanelState();
}

class _OrganizationMembersPanelState extends State<OrganizationMembersPanel> {
  final _emailCtrl = TextEditingController();
  final _searchCtrl = TextEditingController();
  String _selectedRole = 'Member';
  String _searchQuery = '';
  bool _isBusy = false;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _showMsg(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _sendInvite() async {
    final orgId = widget.org?.organizationId ?? '';
    final email = _emailCtrl.text.trim();
    if (orgId.isEmpty || email.isEmpty || _isBusy) return;
    setState(() => _isBusy = true);
    final res = await widget.dataSource.inviteMember(
      organizationId: orgId,
      email: email,
      orgRole: _selectedRole,
    );
    if (!mounted) return;
    setState(() => _isBusy = false);
    if (res['success'] == true) {
      _emailCtrl.clear();
      // No email is sent, so do not claim delivery to someone without an account.
      _showMsg(
        context.pick(
          'Invitation saved. No email is sent: if they have no SKAVIA account yet, ask them to sign up with this email.',
          'আমন্ত্রণ সংরক্ষণ হয়েছে। কোনো ইমেইল যায় না: তাঁর SKAVIA অ্যাকাউন্ট না থাকলে এই ইমেইল দিয়ে সাইন আপ করতে বলুন।',
        ),
      );
      widget.onRefresh();
    } else {
      _showMsg(res['error']?.toString() ?? 'Could not send invitation.');
    }
  }

  Future<void> _respondIncoming(
    OrganizationInvitationRecord inv,
    String action,
  ) async {
    if (_isBusy) return;
    setState(() => _isBusy = true);
    final res = await widget.dataSource.respondToInvitation(
      invitationId: inv.invitationId,
      action: action,
    );
    if (!mounted) return;
    setState(() => _isBusy = false);
    if (res['success'] == true) {
      _showMsg(
        action == 'accept'
            ? context.pick('Invitation accepted.', 'আমন্ত্রণ গ্রহণ করা হয়েছে।')
            : context.pick(
                'Invitation declined.',
                'আমন্ত্রণ প্রত্যাখ্যান করা হয়েছে।',
              ),
      );
      widget.onRefresh();
    } else {
      _showMsg(res['error']?.toString() ?? 'Could not respond to invitation.');
    }
  }

  Future<void> _manageOutgoing(
    OrganizationInvitationRecord inv,
    String action,
  ) async {
    if (_isBusy) return;
    setState(() => _isBusy = true);
    final res = await widget.dataSource.manageInvitation(
      invitationId: inv.invitationId,
      action: action,
    );
    if (!mounted) return;
    setState(() => _isBusy = false);
    if (res['success'] == true) {
      _showMsg(context.pick('Invitation updated.', 'আমন্ত্রণ আপডেট হয়েছে।'));
      widget.onRefresh();
    } else {
      _showMsg(res['error']?.toString() ?? 'Could not update invitation.');
    }
  }

  Future<void> _changeRole(
    OrganizationMemberRecord member,
    String newRole,
  ) async {
    final orgId = widget.org?.organizationId ?? '';
    if (orgId.isEmpty || _isBusy) return;
    setState(() => _isBusy = true);
    final res = await widget.dataSource.changeMemberRole(
      organizationId: orgId,
      memberId: member.memberId,
      newRole: newRole,
    );
    if (!mounted) return;
    setState(() => _isBusy = false);
    if (res['success'] == true) {
      _showMsg(
        context.pick('Member role updated.', 'সদস্যের ভূমিকা আপডেট হয়েছে।'),
      );
      widget.onRefresh();
    } else {
      _showMsg(res['error']?.toString() ?? 'Could not update role.');
    }
  }

  Future<void> _confirmAndRemove(OrganizationMemberRecord member) async {
    final orgId = widget.org?.organizationId ?? '';
    if (orgId.isEmpty || _isBusy) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(context.pick('Remove Member?', 'সদস্য সরাবেন?')),
        content: Text(
          context.pick(
            'Remove ${member.fullName} from this organization?',
            '${member.fullName}-কে এই প্রতিষ্ঠান থেকে সরাতে চান?',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(context.pick('Cancel', 'বাতিল')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(context.pick('Remove', 'সরান')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _isBusy = true);
    final res = await widget.dataSource.removeMember(
      organizationId: orgId,
      memberId: member.memberId,
    );
    if (!mounted) return;
    setState(() => _isBusy = false);
    if (res['success'] == true) {
      _showMsg(context.pick('Member removed.', 'সদস্য সরানো হয়েছে।'));
      widget.onRefresh();
    } else {
      _showMsg(res['error']?.toString() ?? 'Could not remove member.');
    }
  }

  Future<void> _confirmAndLeave(OrganizationMemberRecord me) async {
    final orgId = widget.org?.organizationId ?? '';
    if (orgId.isEmpty || _isBusy) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(context.pick('Leave organization?', 'প্রতিষ্ঠান ছাড়বেন?')),
        content: Text(
          context.pick(
            'You will lose access to its projects until you are invited again.',
            'আবার আমন্ত্রণ না পাওয়া পর্যন্ত এর প্রজেক্টগুলো দেখতে পারবেন না।',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(context.pick('Cancel', 'বাতিল')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(context.pick('Leave', 'ছেড়ে দিন')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _isBusy = true);
    final res = await widget.dataSource.removeMember(
      organizationId: orgId,
      memberId: me.memberId,
    );
    if (!mounted) return;
    setState(() => _isBusy = false);
    if (res['success'] == true) {
      _showMsg(
        context.pick('You left the organization.', 'আপনি প্রতিষ্ঠান ছেড়েছেন।'),
      );
      widget.onRefresh();
    } else {
      _showMsg(
        localizedOrNull(res['error']) ??
            context.pick('Could not leave.', 'ছাড়া যায়নি।'),
      );
    }
  }

  Future<void> _confirmTransferOwnership(
    OrganizationMemberRecord member,
  ) async {
    final orgId = widget.org?.organizationId ?? '';
    if (orgId.isEmpty || _isBusy) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          context.pick('Transfer Ownership?', 'মালিকানা হস্তান্তর করবেন?'),
        ),
        content: Text(
          context.pick(
            'Transfer Organization Owner role to ${member.fullName}? You will become an Admin.',
            '${member.fullName}-কে প্রতিষ্ঠানের মালিকানা দিতে চান? আপনি Admin হয়ে যাবেন।',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(context.pick('Cancel', 'বাতিল')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(context.pick('Transfer', 'হস্তান্তর করুন')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _isBusy = true);
    final res = await widget.dataSource.transferOwnership(
      organizationId: orgId,
      newOwnerUserId: member.userId,
    );
    if (!mounted) return;
    setState(() => _isBusy = false);
    if (res['success'] == true) {
      _showMsg(
        context.pick('Ownership transferred.', 'মালিকানা হস্তান্তর সম্পন্ন।'),
      );
      widget.onRefresh();
    } else {
      _showMsg(res['error']?.toString() ?? 'Could not transfer ownership.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = context.skavia;
    final members = widget.org?.members ?? const <OrganizationMemberRecord>[];
    final filtered = members.where((m) {
      if (_searchQuery.isEmpty) return true;
      final q = _searchQuery.toLowerCase();
      return m.fullName.toLowerCase().contains(q) ||
          m.orgRole.toLowerCase().contains(q) ||
          (m.email?.toLowerCase().contains(q) ?? false);
    }).toList();

    final availableInviteRoles = widget.isOwner
        ? const ['Admin', 'Manager', 'Member']
        : const ['Manager', 'Member'];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.incomingInvitations.isNotEmpty) ...[
          Text(
            context.pick('Pending Invitations for You', 'আপনার জন্য আমন্ত্রণ'),
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          ...widget.incomingInvitations.map(
            (inv) => Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: tokens.cardBg,
                borderRadius: BorderRadius.circular(AppDimensions.radiusMd),
                border: Border.all(color: tokens.brandAccent),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${inv.organizationName ?? 'Organization'} (${inv.orgRole})',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: _isBusy
                        ? null
                        : () => _respondIncoming(inv, 'reject'),
                    child: Text(context.pick('Decline', 'না')),
                  ),
                  FilledButton(
                    onPressed: _isBusy
                        ? null
                        : () => _respondIncoming(inv, 'accept'),
                    child: Text(context.pick('Accept', 'গ্রহণ')),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],
        if (widget.org != null && widget.isAdminOrOwner) ...[
          Text(
            context.pick('Invite Member', 'সদস্য আমন্ত্রণ জানান'),
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          AppTextField(
            controller: _emailCtrl,
            label: context.pick('Member Email', 'সদস্যের ইমেইল'),
            prefixIcon: const Icon(Icons.email_outlined),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: availableInviteRoles.map((r) {
              return ChoiceChip(
                label: Text(r),
                selected: _selectedRole == r,
                onSelected: (_) => setState(() => _selectedRole = r),
              );
            }).toList(),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: AppButton(
              text: _isBusy
                  ? context.pick('Sending...', 'পাঠানো হচ্ছে...')
                  : context.pick('Send Invitation', 'আমন্ত্রণ পাঠান'),
              onPressed: _isBusy ? null : _sendInvite,
            ),
          ),
          const SizedBox(height: 16),
        ],
        if (members.isNotEmpty) ...[
          AppTextField(
            controller: _searchCtrl,
            label: context.pick('Search members', 'সদস্য খুঁজুন'),
            prefixIcon: const Icon(Icons.search_rounded),
            onChanged: (v) => setState(() => _searchQuery = v.trim()),
          ),
          const SizedBox(height: 10),
        ],
        if (widget.org != null || widget.incomingInvitations.isEmpty) ...[
          Text(
            context.pick(
              'Members (${filtered.length})',
              'সদস্যবৃন্দ (${filtered.length})',
            ),
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
        ],
        if (filtered.isEmpty &&
            widget.org == null &&
            widget.incomingInvitations.isNotEmpty)
          const SizedBox.shrink()
        else if (filtered.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: tokens.cardBg,
              borderRadius: BorderRadius.circular(AppDimensions.radiusMd),
              border: Border.all(color: tokens.border),
            ),
            child: Text(
              widget.org == null
                  ? context.pick(
                      'Save the organization profile to register your Owner seat.',
                      'আপনার ওনার (Owner) সিট নিবন্ধন করতে প্রতিষ্ঠানের তথ্য সংরক্ষণ করুন।',
                    )
                  : context.pick(
                      'No matching members found.',
                      'কোনো সদস্য পাওয়া যায়নি।',
                    ),
              style: theme.textTheme.bodySmall?.copyWith(
                color: tokens.secondaryText,
              ),
            ),
          )
        else
          ...filtered.map((m) {
            final canManage =
                widget.isAdminOrOwner &&
                m.orgRole != 'Owner' &&
                (widget.isOwner || m.orgRole != 'Admin');
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: tokens.cardBg,
                  borderRadius: BorderRadius.circular(AppDimensions.radiusMd),
                  border: Border.all(color: tokens.border),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.person_outline_rounded, size: 18),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            m.fullName,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (m.email != null && m.email!.isNotEmpty)
                            Text(
                              m.email!,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: tokens.secondaryText,
                              ),
                            ),
                        ],
                      ),
                    ),
                    SkaviaBadge(
                      label: '${m.orgRole} · ${m.status}',
                      tone: m.orgRole == 'Owner'
                          ? SkaviaBadgeTone.primary
                          : SkaviaBadgeTone.neutral,
                    ),
                    if (canManage)
                      PopupMenuButton<String>(
                        onSelected: (action) {
                          if (action == 'remove') {
                            _confirmAndRemove(m);
                          } else if (action == 'transfer') {
                            _confirmTransferOwnership(m);
                          } else {
                            _changeRole(m, action);
                          }
                        },
                        itemBuilder: (_) => [
                          if (widget.isOwner)
                            const PopupMenuItem(
                              value: 'Admin',
                              child: Text('Make Admin'),
                            ),
                          const PopupMenuItem(
                            value: 'Manager',
                            child: Text('Make Manager'),
                          ),
                          const PopupMenuItem(
                            value: 'Member',
                            child: Text('Make Member'),
                          ),
                          if (widget.isOwner && m.status == 'Active')
                            const PopupMenuItem(
                              value: 'transfer',
                              child: Text('Transfer Ownership'),
                            ),
                          const PopupMenuItem(
                            value: 'remove',
                            child: Text('Remove Member'),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            );
          }),
        for (final me in members.where(
          (m) => m.userId == widget.currentUserId && m.orgRole != 'Owner',
        ))
          TextButton.icon(
            onPressed: _isBusy ? null : () => _confirmAndLeave(me),
            icon: const Icon(Icons.logout_rounded, size: 18),
            label: Text(
              context.pick('Leave organization', 'প্রতিষ্ঠান ছেড়ে দিন'),
            ),
          ),
        if (widget.outgoingInvitations.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(
            context.pick('Invitation History', 'আমন্ত্রণের ইতিহাস'),
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          ...widget.outgoingInvitations.map(
            (inv) => Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: tokens.cardBg,
                borderRadius: BorderRadius.circular(AppDimensions.radiusMd),
                border: Border.all(color: tokens.border),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          inv.inviteeEmail,
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          '${inv.orgRole} · ${inv.status}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: tokens.secondaryText,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (inv.status == 'Pending') ...[
                    TextButton(
                      onPressed: _isBusy
                          ? null
                          : () => _manageOutgoing(inv, 'resend'),
                      child: Text(context.pick('Resend', 'আবার পাঠান')),
                    ),
                    TextButton(
                      onPressed: _isBusy
                          ? null
                          : () => _manageOutgoing(inv, 'revoke'),
                      child: Text(context.pick('Revoke', 'বাতিল')),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}
