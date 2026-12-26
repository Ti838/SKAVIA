import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimensions.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/supabase_guard.dart';
import '../../../../core/utils/ui_feedback_helper.dart';
import '../../../../core/utils/uuid_util.dart';
import '../../../chat/data/datasources/chat_remote_datasource.dart';
import '../../../chat/presentation/screens/chat_room_screen.dart';
import '../../../../core/utils/user_error_text.dart';
import '../../../../core/localization/bilingual_text.dart';

/// Booking Request Confirmation Screen.
///
/// Collects schedule (date & time), service address, and notes, resolves the
/// specialist's branch, creates the booking request idempotently via
/// `create_booking_request` (without requiring upfront payment or final price),
/// and opens the booking-linked chat so customer and specialist can agree on
/// the final price before payment is activated.
class BookingConfirmationScreen extends StatefulWidget {
  final String? requirementId;
  final String workerProfileId;
  final String workerName;
  final String tradeTitle;
  final double hourlyRate;
  final String jobTitle;
  final String location;

  const BookingConfirmationScreen({
    super.key,
    this.requirementId,
    required this.workerProfileId,
    required this.workerName,
    required this.tradeTitle,
    required this.hourlyRate,
    required this.jobTitle,
    required this.location,
  });

  @override
  State<BookingConfirmationScreen> createState() =>
      _BookingConfirmationScreenState();
}

/// First sensible slot to suggest: at least two hours away, between 8 AM and
/// 6 PM. Customers can still pick any future time themselves.
DateTime suggestedBookingStart(DateTime now) {
  final earliest = now.add(const Duration(hours: 2));
  if (earliest.hour < 8) {
    return DateTime(earliest.year, earliest.month, earliest.day, 10);
  }
  if (earliest.hour >= 18) {
    return DateTime(earliest.year, earliest.month, earliest.day + 1, 10);
  }
  return DateTime(
    earliest.year,
    earliest.month,
    earliest.day,
    earliest.hour,
    (earliest.minute ~/ 15) * 15,
  );
}

class _BookingConfirmationScreenState extends State<BookingConfirmationScreen> {
  final _notesController = TextEditingController();
  late final TextEditingController _addressController;

  late DateTime _selectedDateTime;
  late String _idempotencyKey;
  bool _isSubmitting = false;

  String? _resolvedBranchId;
  String? _resolvedBranchName;
  String? _resolvedWorkerUserId;
  double _estimatedRate = 0.0;

  @override
  void initState() {
    super.initState();
    _addressController = TextEditingController(text: widget.location);
    _selectedDateTime = suggestedBookingStart(DateTime.now());
    _estimatedRate = widget.hourlyRate;
    _idempotencyKey =
        'bk_${widget.workerProfileId}_${DateTime.now().microsecondsSinceEpoch}';
    _resolveWorkerBranch();
  }

  @override
  void dispose() {
    _notesController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  Future<void> _resolveWorkerBranch() async {
    if (!UuidUtil.isValidUuid(widget.workerProfileId)) return;
    final client = tryGetSupabaseClient();
    if (client == null) return;
    try {
      final wp = await client
          .from('worker_profiles')
          .select('user_id, branch_id, expected_rate, branches(name)')
          .eq('worker_profile_id', widget.workerProfileId)
          .maybeSingle();
      if (!mounted || wp == null) return;
      final branch = wp['branches'] as Map<String, dynamic>?;
      final dbRate = (wp['expected_rate'] as num?)?.toDouble() ?? 0.0;
      setState(() {
        _resolvedWorkerUserId = wp['user_id']?.toString();
        _resolvedBranchId = wp['branch_id']?.toString();
        _resolvedBranchName = branch?['name']?.toString();
        if (_estimatedRate <= 0 && dbRate > 0) {
          _estimatedRate = dbRate;
        }
      });
    } catch (e) {
      debugPrint('Branch resolution lookup failed: $e');
    }
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDateTime.isBefore(now) ? now : _selectedDateTime,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 90)),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _selectedDateTime = DateTime(
        picked.year,
        picked.month,
        picked.day,
        _selectedDateTime.hour,
        _selectedDateTime.minute,
      );
    });
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_selectedDateTime),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _selectedDateTime = DateTime(
        _selectedDateTime.year,
        _selectedDateTime.month,
        _selectedDateTime.day,
        picked.hour,
        picked.minute,
      );
    });
  }

  Future<void> _submitBooking() async {
    if (_isSubmitting) return;
    final user = FirebaseAuth.instance.currentUser;
    final client = tryGetSupabaseClient();

    if (user == null || client == null) {
      UiFeedbackHelper.showError(
        context,
        pickText(
          'Please sign in to create a booking request.',
          'বুকিং করতে সাইন ইন করুন।',
        ),
      );
      return;
    }

    if (!UuidUtil.isValidUuid(widget.workerProfileId)) {
      UiFeedbackHelper.showError(
        context,
        pickText(
          'Invalid specialist profile selected.',
          'বাছাই করা বিশেষজ্ঞের প্রোফাইল সঠিক নয়।',
        ),
      );
      return;
    }

    final address = _addressController.text.trim();
    if (address.isEmpty) {
      UiFeedbackHelper.showError(
        context,
        pickText(
          'Please enter the service address.',
          'সার্ভিসের ঠিকানা লিখুন।',
        ),
      );
      return;
    }

    if (_selectedDateTime.isBefore(
      DateTime.now().subtract(const Duration(minutes: 5)),
    )) {
      UiFeedbackHelper.showError(
        context,
        pickText(
          'Please select a future date and time.',
          'সামনের কোনো তারিখ ও সময় বেছে নিন।',
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final notes = _notesController.text.trim();
      final res = await client.rpc(
        'create_booking_request',
        params: {
          'p_worker_profile_id': widget.workerProfileId,
          'p_scheduled_at': _selectedDateTime.toUtc().toIso8601String(),
          'p_address': address,
          'p_notes': notes.isEmpty ? null : notes,
          'p_requirement_id': UuidUtil.isValidUuid(widget.requirementId)
              ? widget.requirementId
              : null,
          'p_branch_id': UuidUtil.isValidUuid(_resolvedBranchId)
              ? _resolvedBranchId
              : null,
          'p_estimated_price': _estimatedRate > 0 ? _estimatedRate : null,
          'p_idempotency_key': _idempotencyKey,
        },
      );

      final payload = res is Map<String, dynamic>
          ? res
          : Map<String, dynamic>.from(res as Map);
      final requestId = payload['service_request_id']?.toString() ?? '';
      final workerUserId =
          payload['worker_user_id']?.toString() ?? _resolvedWorkerUserId ?? '';
      String conversationId = payload['conversation_id']?.toString() ?? '';

      if (requestId.isEmpty) {
        throw Exception('Booking request ID was not returned by the server.');
      }

      if (!UuidUtil.isValidUuid(conversationId) && workerUserId.isNotEmpty) {
        final conv = await ChatRemoteDataSource().getOrCreateConversation(
          currentUserId: user.uid,
          otherUserId: workerUserId,
          serviceRequestId: requestId,
        );
        conversationId = conv.conversationId;
      }

      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => ChatRoomScreen(
            conversationId: conversationId,
            otherParticipantName: widget.workerName,
            otherParticipantId: workerUserId,
            serviceRequestId: requestId,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      UiFeedbackHelper.showError(
        context,
        pickText(
          'Could not submit booking request. ${userErrorText(e)}',
          'বুকিংয়ের অনুরোধ পাঠানো যায়নি। ${userErrorText(e)}',
        ),
      );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final tokens = context.skavia;
    final isBn = context.isBengali;

    final dateText = Formatters.localizeDate(
      DateFormat('EEE, d MMM').format(_selectedDateTime),
    );
    final timeText = Formatters.localizeDate(
      DateFormat('h:mm a').format(_selectedDateTime),
    );

    return Scaffold(
      backgroundColor: tokens.canvasBg,
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.surface,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          isBn ? 'বুকিং অনুরোধ' : 'Request Booking',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            color: Theme.of(context).colorScheme.onSurface,
            fontWeight: FontWeight.w700,
          ),
        ),
        centerTitle: false,
      ),
      body: Column(
        children: [
          const SizedBox(height: AppDimensions.paddingSmall),
          Expanded(
            child: Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: tokens.sheetBg,
                borderRadius: AppDimensions.roundedSheetTop,
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(AppDimensions.paddingLarge),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _SpecialistSummaryCard(
                      workerName: widget.workerName,
                      tradeTitle: widget.tradeTitle,
                      location: _resolvedBranchName != null
                          ? '${widget.location} • $_resolvedBranchName'
                          : widget.location,
                    ),
                    const SizedBox(height: AppDimensions.paddingLarge),

                    // Schedule Picker (Date + Time)
                    Text(
                      isBn
                          ? 'তারিখ ও সময় নির্বাচন করুন'
                          : 'Preferred Schedule',
                      style: AppTypography.titleSmall.copyWith(
                        fontWeight: FontWeight.w700,
                        color: colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: _ScheduleChipButton(
                            icon: Icons.calendar_today_rounded,
                            label: isBn ? 'তারিখ' : 'Date',
                            value: dateText,
                            onTap: _pickDate,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _ScheduleChipButton(
                            icon: Icons.access_time_rounded,
                            label: isBn ? 'সময়' : 'Time',
                            value: timeText,
                            onTap: _pickTime,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppDimensions.paddingLarge),

                    // Service Address
                    Text(
                      isBn ? 'সার্ভিসের ঠিকানা' : 'Service Address',
                      style: AppTypography.titleSmall.copyWith(
                        fontWeight: FontWeight.w700,
                        color: colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _addressController,
                      maxLines: 2,
                      decoration: InputDecoration(
                        hintText: isBn
                            ? 'বাড়ি, রোড, এলাকা লিখুন'
                            : 'House, road, area, landmarks',
                        prefixIcon: const Icon(Icons.location_on_outlined),
                        filled: true,
                        fillColor: tokens.subtleCardBg,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: tokens.border),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: tokens.border),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppDimensions.paddingLarge),

                    // Additional Requirements / Notes
                    Text(
                      isBn
                          ? 'কাজের বিবরণ (ঐচ্ছিক)'
                          : 'Work Details & Requirements (Optional)',
                      style: AppTypography.titleSmall.copyWith(
                        fontWeight: FontWeight.w700,
                        color: colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _notesController,
                      maxLines: 3,
                      decoration: InputDecoration(
                        hintText: isBn ? 'সমস্যা বা কাজের বিস্তারিত লিখুন...' : 'Describe the issue, equipment, or special instructions...',
                        filled: true,
                        fillColor: tokens.subtleCardBg,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: tokens.border),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: tokens.border),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppDimensions.paddingLarge),

                    // Estimated Rate Banner (explicitly NOT final price)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: tokens.subtleCardBg,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: tokens.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  isBn
                                      ? 'আনুমানিক হার (চূড়ান্ত মূল্য নয়)'
                                      : 'Estimated Rate (Not Final Price)',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: colorScheme.onSurface,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  _estimatedRate > 0
                                      ? Formatters.formatCurrency(
                                          _estimatedRate,
                                          useBnDigits: isBn,
                                        )
                                      : (isBn
                                            ? 'আলোচনা সাপেক্ষ'
                                            : 'Quote in chat'),
                                  textAlign: TextAlign.end,
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    color: tokens.brandAccent,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            isBn
                                ? 'বুকিং অনুরোধ পাঠানোর পর চ্যাটে বিশেষজ্ঞের সাথে চূড়ান্ত মূল্য নির্ধারণ করুন। মূল্য সম্মত হওয়ার পরই পেমেন্ট চালু হবে।'
                                : 'No payment is charged now. After sending this request, discuss details in the booking chat and accept the specialist\'s quote to activate payment.',
                            style: TextStyle(
                              fontSize: 12,
                              color: colorScheme.onSurfaceVariant,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppDimensions.paddingLarge),

                    // Submit Button -> Creates Request & Opens Chat
                    SizedBox(
                      width: double.infinity,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 52),
                        child: ElevatedButton.icon(
                          onPressed: _isSubmitting ? null : _submitBooking,
                          icon: _isSubmitting
                              ? SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: tokens.onBrandAccent,
                                  ),
                                )
                              : const Icon(Icons.chat_bubble_outline_rounded),
                          label: Text(
                            _isSubmitting
                                ? (isBn
                                      ? 'অনুরোধ পাঠানো হচ্ছে...'
                                      : 'Sending Request...')
                                : (isBn
                                      ? 'বুকিং পাঠান ও চ্যাট শুরু করুন'
                                      : 'Send Request & Open Chat'),
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: tokens.brandAccent,
                            foregroundColor: tokens.onBrandAccent,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(
                              vertical: 14,
                              horizontal: 16,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ScheduleChipButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;

  const _ScheduleChipButton({
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.skavia;
    final colorScheme = context.colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: tokens.subtleCardBg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: tokens.border),
        ),
        child: Row(
          children: [
            Icon(icon, size: 18, color: AppColors.primaryRoyal),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: colorScheme.onSurface,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SpecialistSummaryCard extends StatelessWidget {
  final String workerName;
  final String tradeTitle;
  final String location;

  const _SpecialistSummaryCard({
    required this.workerName,
    required this.tradeTitle,
    required this.location,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.skavia;
    final colorScheme = context.colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: tokens.subtleCardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: tokens.border),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 24,
            backgroundColor: AppColors.primaryRoyal.withValues(alpha: 0.14),
            child: const Icon(
              Icons.engineering_rounded,
              color: AppColors.primaryRoyal,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  workerName,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  tradeTitle,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: tokens.brandAccent,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  location,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
