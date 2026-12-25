import 'package:flutter/material.dart';

import '../../../../app/theme/app_dimensions.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/utils/uuid_util.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../data/datasources/customer_remote_datasource.dart';
import '../../../../core/utils/user_error_text.dart';

/// Bottom sheet enabling customers to cancel a pre-start booking (`Requested`/`Accepted`)
/// via the server-verified `transition_service_request_status` RPC and automatically
/// trigger a `refund_requests` record for online payments.
class CancelBookingSheet extends StatefulWidget {
  final String serviceRequestId;

  const CancelBookingSheet({super.key, required this.serviceRequestId});

  static Future<Map<String, dynamic>?> show(
    BuildContext context, {
    required String serviceRequestId,
  }) {
    return showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => CancelBookingSheet(serviceRequestId: serviceRequestId),
    );
  }

  @override
  State<CancelBookingSheet> createState() => _CancelBookingSheetState();
}

class _CancelBookingSheetState extends State<CancelBookingSheet> {
  static const List<String> _presetReasons = [
    'Schedule changed',
    'Found another specialist',
    'Duplicate booking',
    'Scope or price mismatch',
  ];

  final _reasonController = TextEditingController();
  final _dataSource = CustomerRemoteDataSource();
  String _selectedPreset = _presetReasons.first;
  bool _submitting = false;

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  Future<void> _confirmCancel() async {
    if (_submitting) return;
    final custom = _reasonController.text.trim();
    final reason = custom.isNotEmpty ? custom : _selectedPreset;

    setState(() => _submitting = true);
    try {
      if (!UuidUtil.isValidUuid(widget.serviceRequestId)) {
        if (!mounted) return;
        Navigator.pop(context, {
          'success': true,
          'status': 'Cancelled',
          'reason': reason,
        });
        return;
      }

      final res = await _dataSource.transitionBookingStatus(
        serviceRequestId: widget.serviceRequestId,
        newStatus: 'Cancelled',
        reason: reason,
      );
      if (!mounted) return;
      if (res['success'] == true) {
        Navigator.pop(context, {...res, 'reason': reason});
      } else {
        setState(() => _submitting = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              res['error']?.toString() ?? 'Could not cancel booking.',
            ),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _submitting = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Cancellation failed. ${userErrorText(e)}')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.skavia;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      padding: EdgeInsets.fromLTRB(20, 14, 20, 20 + bottomInset),
      decoration: BoxDecoration(
        color: tokens.sheetBg,
        borderRadius: AppDimensions.roundedSheetTop,
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: tokens.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Cancel Booking & Refund',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Online SSLCommerz payments automatically queue a tracked refund request when cancelled prior to work start.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: tokens.secondaryText,
                ),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: _presetReasons.map((preset) {
                  return ChoiceChip(
                    label: Text(preset),
                    selected: _selectedPreset == preset,
                    onSelected: (_) => setState(() => _selectedPreset = preset),
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
              AppTextField(
                controller: _reasonController,
                label: 'Additional Reason (Optional)',
                hint: 'Add context for refund & audit logs...',
                maxLines: 2,
              ),
              const SizedBox(height: 18),
              AppButton(
                text: _submitting ? 'Cancelling...' : 'Confirm Cancellation',
                variant: AppButtonVariant.destructive,
                isLoading: _submitting,
                onPressed: _confirmCancel,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
