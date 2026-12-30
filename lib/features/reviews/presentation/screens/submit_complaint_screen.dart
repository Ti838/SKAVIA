import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimensions.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/ui_feedback_helper.dart';
import '../../../../core/utils/uuid_util.dart';
import '../../../../shared/widgets/app_app_bar.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../data/datasources/complaint_remote_datasource.dart';
import '../../../../core/localization/bilingual_text.dart';

class SubmitComplaintScreen extends StatefulWidget {
  final String? serviceRequestId;
  final String? projectId;

  /// Prefills used when the report starts from a chat.
  final String? initialCategory;
  final String? initialDescription;

  const SubmitComplaintScreen({
    super.key,
    this.serviceRequestId,
    this.projectId,
    this.initialCategory,
    this.initialDescription,
  });

  @override
  State<SubmitComplaintScreen> createState() => _SubmitComplaintScreenState();
}

class _SubmitComplaintScreenState extends State<SubmitComplaintScreen> {
  final _formKey = GlobalKey<FormState>();
  final ComplaintRemoteDataSource _dataSource = ComplaintRemoteDataSource();
  final TextEditingController _referenceController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();

  String _selectedCategory = 'Work Quality';
  String _selectedRole = 'customer';
  bool _isSubmitting = false;
  List<Map<String, dynamic>> _complaints = [];
  List<Map<String, dynamic>> _tickets = [];

  static const List<String> _customerCategories = [
    'Work Quality',
    'Delay',
    'Behavior',
    'Billing',
    'Payment & Receipt',
    'Technical Issue',
  ];

  static const List<String> _workerCategories = [
    'Account Problem',
    'Verification Problem',
    'Project Assignment Issue',
    'Payment & Payout Question',
    'Customer Dispute',
    'Technical Problem',
  ];

  List<String> get _categories =>
      _selectedRole == 'worker' ? _workerCategories : _customerCategories;

  @override
  void initState() {
    super.initState();
    _referenceController.text =
        widget.serviceRequestId ?? widget.projectId ?? '';
    _descriptionController.text = widget.initialDescription ?? '';
    final category = widget.initialCategory;
    if (category != null && _categories.contains(category)) {
      _selectedCategory = category;
    }
    _loadComplaints();
  }

  @override
  void dispose() {
    _referenceController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _loadComplaints() async {
    final userId = _dataSource.resolveUserId();
    if (_complaints.isEmpty) {
      final cached = _dataSource.getCachedComplaints(userId);
      if (cached.isNotEmpty) {
        setState(() => _complaints = cached);
      }
    }

    final [list, ticketRows] = await Future.wait([
      _dataSource.fetchComplaints(userId),
      _dataSource.fetchSupportTickets(userId),
    ]);
    if (mounted) {
      setState(() {
        _complaints = list;
        _tickets = ticketRows;
      });
    }
  }

  Future<void> _submitComplaint() async {
    if (!_formKey.currentState!.validate() || _isSubmitting) return;
    final userId = _dataSource.resolveUserId();
    if (userId.isEmpty) {
      UiFeedbackHelper.showError(
        context,
        pickText(
          'Authentication required. Please sign in to file a complaint.',
          'অভিযোগ করতে সাইন ইন করুন।',
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    final refInput = _referenceController.text.trim();
    final isUuid = UuidUtil.isValidUuid(refInput);
    final fullDesc = (!isUuid && refInput.isNotEmpty)
        ? '[Ref: $refInput] ${_descriptionController.text.trim()}'
        : _descriptionController.text.trim();

    final payload = <String, dynamic>{
      'complaint_id': UuidUtil.generateUuidV4(),
      'filed_by': userId,
      if (widget.serviceRequestId != null &&
          UuidUtil.isValidUuid(widget.serviceRequestId!))
        'service_request_id': widget.serviceRequestId
      else if (isUuid && widget.projectId == null)
        'service_request_id': refInput,
      if (widget.projectId != null && UuidUtil.isValidUuid(widget.projectId!))
        'project_id': widget.projectId,
      'category': _selectedCategory,
      'description': fullDesc,
      'status': 'Open',
      'created_at': DateTime.now().toIso8601String(),
    };

    final result = await _dataSource.submitComplaintDetailed(
      userId: userId,
      payload: payload,
    );
    final ticketRes = await _dataSource.createSupportTicket(
      userId: userId,
      requesterRole: _selectedRole,
      category: _selectedCategory,
      priority: 'Medium',
      subject: '$_selectedCategory Support Request',
      description: fullDesc,
      serviceRequestId:
          widget.serviceRequestId != null &&
              UuidUtil.isValidUuid(widget.serviceRequestId!)
          ? widget.serviceRequestId
          : (isUuid && widget.projectId == null ? refInput : null),
      projectId:
          widget.projectId != null && UuidUtil.isValidUuid(widget.projectId!)
          ? widget.projectId
          : null,
    );

    if (!mounted) return;
    if (result.error != null && ticketRes.error != null) {
      setState(() => _isSubmitting = false);
      UiFeedbackHelper.showError(
        context,
        localizedText(ticketRes.error ?? result.error!),
      );
      return;
    }

    final newTicket = ticketRes.ticket;
    setState(() {
      _complaints = [payload, ..._complaints];
      if (newTicket != null) {
        _tickets = [newTicket, ..._tickets];
      }
      _descriptionController.clear();
      _isSubmitting = false;
    });

    final ticketNum = newTicket?['ticket_number']?.toString();
    UiFeedbackHelper.showSuccess(
      context,
      ticketNum != null
          ? pickText(
              'Support Ticket $ticketNum opened cleanly.',
              'সাপোর্ট টিকেট $ticketNum খোলা হয়েছে।',
            )
          : result.submittedOnline
          ? pickText(
              'Complaint submitted for admin mediation.',
              'অভিযোগটি মীমাংসার জন্য জমা হয়েছে।',
            )
          : pickText(
              'Complaint queued offline and will sync when connectivity restores.',
              'অভিযোগটি অফলাইনে রাখা হয়েছে। ইন্টারনেট ফিরলে পাঠানো হবে।',
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final tokens = context.skavia;

    return Scaffold(
      appBar: AppAppBar(
        title: context.pick('Submit a Complaint', 'অভিযোগ জমা দিন'),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppDimensions.paddingLarge),
          children: [
            AppCard(
              padding: const EdgeInsets.all(16),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        ChoiceChip(
                          label: Text(
                            context.pick('Customer Support', 'গ্রাহক সহায়তা'),
                          ),
                          selected: _selectedRole == 'customer',
                          onSelected: (_) => setState(() {
                            _selectedRole = 'customer';
                            _selectedCategory = _customerCategories.first;
                          }),
                        ),
                        ChoiceChip(
                          label: Text(
                            context.pick('Worker Support', 'কর্মী সহায়তা'),
                          ),
                          selected: _selectedRole == 'worker',
                          onSelected: (_) => setState(() {
                            _selectedRole = 'worker';
                            _selectedCategory = _workerCategories.first;
                          }),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      context.pick('Issue Category', 'সমস্যার ধরন'),
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: _categories.map((cat) {
                        final selected = _selectedCategory == cat;
                        return InkWell(
                          onTap: () => setState(() => _selectedCategory = cat),
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: selected
                                  ? tokens.brandAccent.withValues(alpha: 0.14)
                                  : colorScheme.surfaceContainerHighest
                                        .withValues(alpha: 0.45),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: selected
                                    ? tokens.brandAccent
                                    : tokens.subtleBorder,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (selected) ...[
                                  Icon(
                                    Icons.check_rounded,
                                    size: 14,
                                    color: tokens.brandAccent,
                                  ),
                                  const SizedBox(width: 5),
                                ],
                                Flexible(
                                  child: Text(
                                    context.localized(cat),
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: selected
                                          ? FontWeight.w800
                                          : FontWeight.w600,
                                      color: selected
                                          ? tokens.brandAccent
                                          : colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 14),
                    AppTextField(
                      controller: _referenceController,
                      label: context.pick(
                        'Booking / Project Reference (Optional)',
                        'বুকিং / প্রজেক্ট রেফারেন্স (ঐচ্ছিক)',
                      ),
                      hint: context.pick(
                        'Service request ID or description',
                        'সার্ভিস অনুরোধের আইডি বা বিবরণ',
                      ),
                      prefixIcon: const Icon(Icons.tag_rounded),
                    ),
                    const SizedBox(height: 14),
                    AppTextField(
                      controller: _descriptionController,
                      label: context.pick(
                        'Describe What Happened',
                        'কী হয়েছে তা লিখুন',
                      ),
                      hint: context.pick(
                        'Provide timeline, specialist details & expected resolution',
                        'কখন কী হয়েছে, বিশেষজ্ঞের তথ্য ও আপনি কী সমাধান চান তা লিখুন',
                      ),
                      maxLines: 4,
                      validator: (val) => val == null || val.trim().length < 15
                          ? context.pick(
                              'Please describe the issue in at least 15 characters',
                              'অন্তত ১৫ অক্ষরে সমস্যাটি লিখুন',
                            )
                          : null,
                    ),
                    const SizedBox(height: 16),
                    AppButton(
                      text: context.pick('Send complaint', 'অভিযোগ জমা দিন'),
                      isLoading: _isSubmitting,
                      onPressed: _submitComplaint,
                    ),
                  ],
                ),
              ),
            ),

            if (_tickets.isNotEmpty) ...[
              const SizedBox(height: 22),
              Text(
                context.pick('Tracked Support Tickets', 'আপনার সাপোর্ট টিকেট'),
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 10),
              ..._tickets.map((t) {
                final tNum = t['ticket_number']?.toString() ?? 'SKV-TKT';
                final tStatus = t['status']?.toString() ?? 'OPEN';
                final canReopen = tStatus == 'RESOLVED' || tStatus == 'CLOSED';
                final reply = ComplaintRemoteDataSource.latestReply(
                  t,
                  _dataSource.resolveUserId(),
                );
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: AppCard(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              '$tNum · ${context.localized((t['category'] ?? '').toString())}',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: tokens.brandAccent,
                              ),
                            ),
                            Text(
                              context.localized(tStatus),
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: canReopen
                                    ? AppColors.success
                                    : AppColors.warning,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          t['description']?.toString() ?? '',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                        if (reply != null) ...[
                          const SizedBox(height: 8),
                          Text(
                            context.pick(
                              'SKAVIA replied: $reply',
                              'SKAVIA-র উত্তর: $reply',
                            ),
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: colorScheme.onSurface,
                            ),
                          ),
                        ],
                        if (canReopen) ...[
                          const SizedBox(height: 8),
                          TextButton(
                            onPressed: () async {
                              final err = await _dataSource.reopenSupportTicket(
                                userId: _dataSource.resolveUserId(),
                                ticketId: t['ticket_id'].toString(),
                                requesterRole: _selectedRole,
                                reason:
                                    'Reopened by user from SKAVIA mobile app',
                              );
                              if (!context.mounted) return;
                              if (err != null) {
                                UiFeedbackHelper.showError(context, err);
                              } else {
                                UiFeedbackHelper.showSuccess(
                                  context,
                                  context.pick(
                                    'Ticket $tNum reopened.',
                                    'টিকেট $tNum আবার খোলা হয়েছে।',
                                  ),
                                );
                                _loadComplaints();
                              }
                            },
                            child: Text(
                              context.pick('Reopen Ticket', 'টিকেট আবার খুলুন'),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              }),
            ],
            if (_complaints.isNotEmpty) ...[
              const SizedBox(height: 22),
              Text(
                context.pick(
                  'Your Recent Complaints',
                  'আপনার সাম্প্রতিক অভিযোগ',
                ),
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 10),
              ..._complaints.map((c) {
                final status = c['status']?.toString() ?? 'Open';
                final isResolved = status == 'Resolved' || status == 'Closed';
                final badgeColor = isResolved
                    ? AppColors.success
                    : AppColors.warning;
                final createdAt = DateTime.tryParse(
                  c['created_at']?.toString() ?? '',
                );

                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: AppCard(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                context.localized(
                                  c['category']?.toString() ?? 'General',
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w800,
                                  color: colorScheme.onSurface,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: badgeColor.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                context.localized(status).toUpperCase(),
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  color: badgeColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          c['description']?.toString() ?? '',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: colorScheme.onSurfaceVariant,
                            height: 1.4,
                          ),
                        ),
                        if (createdAt != null) ...[
                          const SizedBox(height: 6),
                          Text(
                            Formatters.formatDateTime(createdAt),
                            style: TextStyle(
                              fontSize: 11,
                              color: tokens.mutedText,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              }),
            ],
          ],
        ),
      ),
    );
  }
}
