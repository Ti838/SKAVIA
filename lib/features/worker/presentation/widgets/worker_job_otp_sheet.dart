import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimensions.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/utils/supabase_guard.dart';
import '../../../../core/utils/uuid_util.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../core/utils/user_error_text.dart';
import '../../../../core/localization/bilingual_text.dart';

/// Modal bottom sheet for workers to enter customer 4-digit OTP.
/// Verifies server-side via `verify_job_otp_and_release_escrow` RPC when
/// [serviceRequestId] is a live UUID; falls back to [expectedOtp] only in local/unit tests.
class WorkerJobOtpSheet extends StatefulWidget {
  final String? serviceRequestId;
  final String expectedOtp;
  final VoidCallback onOtpVerified;

  const WorkerJobOtpSheet({
    super.key,
    this.serviceRequestId,
    required this.expectedOtp,
    required this.onOtpVerified,
  });

  static void show(
    BuildContext context, {
    String? serviceRequestId,
    required String expectedOtp,
    required VoidCallback onOtpVerified,
  }) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => WorkerJobOtpSheet(
        serviceRequestId: serviceRequestId,
        expectedOtp: expectedOtp,
        onOtpVerified: onOtpVerified,
      ),
    );
  }

  @override
  State<WorkerJobOtpSheet> createState() => _WorkerJobOtpSheetState();
}

class _WorkerJobOtpSheetState extends State<WorkerJobOtpSheet> {
  final TextEditingController _otpController = TextEditingController();
  bool _isVerifyingOtp = false;
  String? _errorText;

  @override
  void dispose() {
    _otpController.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    if (_isVerifyingOtp) return;
    final entered = _otpController.text.trim();
    if (!RegExp(r'^\d{4}$').hasMatch(entered)) {
      setState(() {
        _errorText = pickText(
          'Invalid OTP! Enter the 4-digit numeric code from the customer.',
          'কোডটি সঠিক নয়! গ্রাহকের কাছ থেকে পাওয়া ৪-সংখ্যার কোড লিখুন।',
        );
      });
      return;
    }

    final reqId = widget.serviceRequestId;
    final client = tryGetSupabaseClient();
    if (reqId != null && UuidUtil.isValidUuid(reqId) && client != null) {
      setState(() {
        _isVerifyingOtp = true;
        _errorText = null;
      });
      try {
        final raw = await client.rpc(
          'verify_job_otp_and_release_escrow',
          params: {'p_service_request_id': reqId, 'p_otp': entered},
        );
        final res = raw is Map
            ? Map<String, dynamic>.from(raw)
            : const <String, dynamic>{};

        if (!mounted) return;
        if (res['success'] == true) {
          Navigator.pop(context);
          widget.onOtpVerified();
          return;
        }

        final serverErr =
            localizedOrNull(res['error']) ??
            pickText(
              'Invalid OTP! Please ask the customer for the correct 4-digit code.',
              'কোডটি সঠিক নয়! গ্রাহকের কাছ থেকে সঠিক ৪-সংখ্যার কোড নিন।',
            );
        setState(() {
          _isVerifyingOtp = false;
          _errorText = serverErr;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(serverErr), backgroundColor: AppColors.error),
        );
      } catch (e) {
        if (!mounted) return;
        setState(() {
          _isVerifyingOtp = false;
          _errorText = pickText(
            'Unable to verify OTP with server. ${userErrorText(e)}',
            'কোড যাচাই করা যায়নি। ${userErrorText(e)}',
          );
        });
      }
      return;
    }

    // Fallback strictly for isolated widget tests or pre-migration offline rows.
    final expected = widget.expectedOtp.trim();
    if (expected.isNotEmpty && entered == expected) {
      setState(() {
        _isVerifyingOtp = true;
        _errorText = null;
      });
      Navigator.pop(context);
      widget.onOtpVerified();
    } else {
      setState(() {
        _isVerifyingOtp = false;
        _errorText = pickText(
          'Invalid OTP! Please ask the customer for the correct 4-digit code.',
          'কোডটি সঠিক নয়! গ্রাহকের কাছ থেকে সঠিক ৪-সংখ্যার কোড নিন।',
        );
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_errorText!), backgroundColor: AppColors.error),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.skavia;
    final colorScheme = context.colorScheme;

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Container(
        padding: const EdgeInsets.all(AppDimensions.paddingLarge),
        decoration: BoxDecoration(
          color: tokens.sheetBg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          border: Border(top: BorderSide(color: tokens.border)),
        ),
        child: SingleChildScrollView(
          physics: const ClampingScrollPhysics(),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 5,
                  decoration: BoxDecoration(
                    color: tokens.border,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              const SizedBox(height: AppDimensions.paddingMedium),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: tokens.softPeachBg,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.verified_user_rounded,
                      color: tokens.brandAccent,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: AppDimensions.paddingMedium),
                  Expanded(
                    child: Text(
                      context.pick(
                        'Enter Customer Job OTP',
                        'গ্রাহকের কাজ শেষের কোড লিখুন',
                      ),
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: colorScheme.onSurface,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                context.pick(
                  'Ask the customer for their 4-digit secret Job Completion OTP to confirm satisfactory finish and release your payout.',
                  'গ্রাহক কাজ দেখে সন্তুষ্ট হলে তাঁর কাছ থেকে ৪-সংখ্যার গোপন কাজ শেষের কোডটি নিন। কোড দিলে আপনার পাওনা ছাড় হবে।',
                ),
                style: TextStyle(
                  fontSize: 13,
                  color: tokens.secondaryText,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 20),
              TextField(
                controller: _otpController,
                keyboardType: TextInputType.number,
                maxLength: 4,
                textAlign: TextAlign.center,
                onChanged: (_) {
                  if (_errorText != null) setState(() => _errorText = null);
                },
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 12,
                  color: tokens.brandAccent,
                ),
                decoration: InputDecoration(
                  counterText: '',
                  hintText: '••••',
                  hintStyle: TextStyle(color: tokens.mutedText),
                  errorText: _errorText,
                  filled: true,
                  fillColor: tokens.subtleCardBg,
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: tokens.border),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(
                      color: tokens.brandAccent,
                      width: 1.5,
                    ),
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: AppButton(
                  text: context.pick(
                    'Verify & Release Earnings ৳',
                    'যাচাই করে পাওনা ছাড়ুন ৳',
                  ),
                  isLoading: _isVerifyingOtp,
                  onPressed: _verify,
                ),
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }
}
