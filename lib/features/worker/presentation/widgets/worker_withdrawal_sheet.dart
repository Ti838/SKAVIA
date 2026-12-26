import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimensions.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../core/localization/bilingual_text.dart';
import '../../../../core/utils/formatters.dart';

/// Modal bottom sheet allowing workers to request bKash, Nagad, or Bank payouts.
class WorkerWithdrawalSheet extends StatefulWidget {
  final double availableBalance;
  final void Function(double amount, String method)? onConfirmWithdrawal;
  final void Function(double amount, String method, String destination)?
  onSubmitWithdrawal;
  final String? initialDestination;

  const WorkerWithdrawalSheet({
    super.key,
    required this.availableBalance,
    this.onConfirmWithdrawal,
    this.onSubmitWithdrawal,
    this.initialDestination,
  });

  static Future<void> show(
    BuildContext context, {
    required double availableBalance,
    void Function(double amount, String method)? onConfirmWithdrawal,
    void Function(double amount, String method, String destination)?
    onSubmitWithdrawal,
    String? initialDestination,
  }) {
    if (availableBalance <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            pickText(
              'No available balance to withdraw. Complete jobs to earn payouts.',
              'তোলার মতো টাকা নেই। আয় করতে কাজ শেষ করুন।',
            ),
          ),
          backgroundColor: AppColors.error,
        ),
      );
      return Future.value();
    }

    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => WorkerWithdrawalSheet(
        availableBalance: availableBalance,
        onConfirmWithdrawal: onConfirmWithdrawal,
        onSubmitWithdrawal: onSubmitWithdrawal,
        initialDestination: initialDestination,
      ),
    );
  }

  @override
  State<WorkerWithdrawalSheet> createState() => _WorkerWithdrawalSheetState();
}

class _WorkerWithdrawalSheetState extends State<WorkerWithdrawalSheet> {
  final TextEditingController _amountController = TextEditingController();
  late final TextEditingController _destinationController;
  String _selectedMethod = 'bKash';
  String? _errorText;
  String? _destinationError;

  bool get _usesDestinationField => widget.onSubmitWithdrawal != null;

  @override
  void initState() {
    super.initState();
    _destinationController = TextEditingController(
      text: widget.initialDestination ?? '',
    );
  }

  @override
  void dispose() {
    _amountController.dispose();
    _destinationController.dispose();
    super.dispose();
  }

  void _submit() {
    final enteredAmount = double.tryParse(_amountController.text.trim()) ?? 0.0;
    if (enteredAmount <= 0) {
      setState(
        () => _errorText = pickText(
          'Enter a valid amount greater than ৳ 0.',
          '৳ ০-এর বেশি সঠিক পরিমাণ লিখুন।',
        ),
      );
      return;
    }
    if (enteredAmount > widget.availableBalance) {
      setState(
        () => _errorText = pickText(
          'Amount cannot exceed available balance (৳ ${widget.availableBalance.toStringAsFixed(0)}).',
          'তোলার মতো টাকার (৳ ${Formatters.toBengaliDigits(widget.availableBalance.toStringAsFixed(0))}) চেয়ে বেশি লেখা যাবে না।',
        ),
      );
      return;
    }

    if (_usesDestinationField) {
      final dest = _destinationController.text.trim();
      if (_selectedMethod == 'Bank') {
        if (dest.length < 6) {
          setState(
            () => _destinationError = pickText(
              'Enter your bank name & account number (min 6 characters).',
              'ব্যাংকের নাম ও অ্যাকাউন্ট নম্বর লিখুন (অন্তত ৬ অক্ষর)।',
            ),
          );
          return;
        }
      } else {
        final cleanDigits = dest.replaceAll(RegExp(r'[^0-9]'), '');
        if (!RegExp(r'^(88)?01[3-9][0-9]{8}$').hasMatch(cleanDigits)) {
          setState(
            () => _destinationError = pickText(
              'Enter a valid Bangladesh $_selectedMethod number (01XXXXXXXXX).',
              'সঠিক বাংলাদেশি $_selectedMethod নম্বর লিখুন (01XXXXXXXXX)।',
            ),
          );
          return;
        }
      }

      Navigator.pop(context);
      widget.onSubmitWithdrawal!(enteredAmount, _selectedMethod, dest);
      return;
    }

    Navigator.pop(context);
    widget.onConfirmWithdrawal?.call(enteredAmount, _selectedMethod);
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
              Text(
                context.pick('Withdraw earnings', 'আয়ের টাকা তুলুন'),
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                context.pick(
                  'Available for payout: ৳ ${widget.availableBalance.toStringAsFixed(0)}',
                  'তোলা যাবে: ৳ ${Formatters.toBengaliDigits(widget.availableBalance.toStringAsFixed(0))}',
                ),
                style: TextStyle(fontSize: 13, color: tokens.secondaryText),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: ['bKash', 'Nagad', 'Bank'].map((m) {
                  final isSel = _selectedMethod == m;
                  return InkWell(
                    onTap: () => setState(() {
                      _selectedMethod = m;
                      _destinationError = null;
                    }),
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: isSel ? tokens.softBlueBg : tokens.subtleCardBg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isSel ? tokens.brandAccent : tokens.border,
                          width: 1.5,
                        ),
                      ),
                      child: Text(
                        context.localized(m),
                        style: TextStyle(
                          fontWeight: isSel ? FontWeight.w800 : FontWeight.w500,
                          color: isSel
                              ? tokens.brandAccent
                              : colorScheme.onSurface,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _amountController,
                keyboardType: TextInputType.number,
                style: TextStyle(color: colorScheme.onSurface),
                onChanged: (_) {
                  if (_errorText != null) setState(() => _errorText = null);
                },
                decoration: InputDecoration(
                  labelText: context.pick(
                    'Withdraw Amount (BDT)',
                    'কত টাকা তুলবেন (টাকা)',
                  ),
                  hintText: 'e.g. 1000',
                  prefixText: '৳ ',
                  errorText: _errorText,
                  filled: true,
                  fillColor: tokens.inputBg,
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: tokens.border),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(
                      color: tokens.brandAccent,
                      width: 1.5,
                    ),
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
              if (_usesDestinationField) ...[
                const SizedBox(height: 12),
                TextField(
                  controller: _destinationController,
                  keyboardType: _selectedMethod == 'Bank'
                      ? TextInputType.text
                      : TextInputType.phone,
                  style: TextStyle(color: colorScheme.onSurface),
                  onChanged: (_) {
                    if (_destinationError != null) {
                      setState(() => _destinationError = null);
                    }
                  },
                  decoration: InputDecoration(
                    labelText: _selectedMethod == 'Bank'
                        ? context.pick(
                            'Bank Name & Account Number',
                            'ব্যাংকের নাম ও অ্যাকাউন্ট নম্বর',
                          )
                        : context.pick(
                            '$_selectedMethod Personal Wallet Number',
                            '$_selectedMethod পার্সোনাল ওয়ালেট নম্বর',
                          ),
                    hintText: _selectedMethod == 'Bank'
                        ? context.pick(
                            'e.g. City Bank A/C 142XXXXXXXX',
                            'যেমন: City Bank A/C 142XXXXXXXX',
                          )
                        : context.pick('e.g. 017XXXXXXXX', 'যেমন: 017XXXXXXXX'),
                    errorText: _destinationError,
                    filled: true,
                    fillColor: tokens.inputBg,
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: tokens.border),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(
                        color: tokens.brandAccent,
                        width: 1.5,
                      ),
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: AppButton(
                  text: context.pick(
                    'Confirm Withdrawal',
                    'টাকা তোলা নিশ্চিত করুন',
                  ),
                  onPressed: _submit,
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
