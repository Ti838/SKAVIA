import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../core/extensions/context_extensions.dart';

class QuoteProposalResult {
  final double amountBdt;
  final String? breakdown;
  final String? terms;

  const QuoteProposalResult({
    required this.amountBdt,
    this.breakdown,
    this.terms,
  });
}

class QuoteProposalSheet extends StatefulWidget {
  final bool isCounterOffer;
  final double? initialAmount;

  const QuoteProposalSheet({
    super.key,
    required this.isCounterOffer,
    this.initialAmount,
  });

  static Future<QuoteProposalResult?> show(
    BuildContext context, {
    required bool isCounterOffer,
    double? initialAmount,
  }) {
    return showModalBottomSheet<QuoteProposalResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => QuoteProposalSheet(
        isCounterOffer: isCounterOffer,
        initialAmount: initialAmount,
      ),
    );
  }

  @override
  State<QuoteProposalSheet> createState() => _QuoteProposalSheetState();
}

class _QuoteProposalSheetState extends State<QuoteProposalSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _amountCtrl;
  final TextEditingController _breakdownCtrl = TextEditingController();
  final TextEditingController _termsCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _amountCtrl = TextEditingController(
      text: widget.initialAmount != null && widget.initialAmount! > 0
          ? widget.initialAmount!.toStringAsFixed(0)
          : '',
    );
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _breakdownCtrl.dispose();
    _termsCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    final parsed = double.tryParse(_amountCtrl.text.trim()) ?? 0;
    Navigator.of(context).pop(
      QuoteProposalResult(
        amountBdt: parsed,
        breakdown: _breakdownCtrl.text.trim().isEmpty
            ? null
            : _breakdownCtrl.text.trim(),
        terms: _termsCtrl.text.trim().isEmpty ? null : _termsCtrl.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.skavia;
    final colorScheme = context.colorScheme;
    final isBn = context.isBengali;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Container(
      padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + bottomInset),
      decoration: BoxDecoration(
        color: tokens.cardBg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.isCounterOffer
                    ? (isBn
                          ? 'পাল্টা মূল্য প্রস্তাব পাঠান'
                          : 'Send Counter-Offer')
                    : (isBn ? 'মূল্য প্রস্তাব পাঠান' : 'Submit Price Proposal'),
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _amountCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: isBn
                      ? 'মোট মূল্য (৳ টাকা)'
                      : 'Proposed Amount (BDT ৳)',
                  prefixText: '৳ ',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                validator: (val) {
                  final n = double.tryParse((val ?? '').trim());
                  if (n == null || n <= 0) {
                    return isBn
                        ? '০ টাকার বেশি সঠিক মূল্য দিন'
                        : 'Enter a valid amount > 0';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _breakdownCtrl,
                maxLines: 2,
                decoration: InputDecoration(
                  labelText: isBn
                      ? 'কাজের বিবরণ / খরচ বিশ্লেষণ (ঐচ্ছিক)'
                      : 'Scope / Cost Breakdown (Optional)',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _termsCtrl,
                decoration: InputDecoration(
                  labelText: isBn
                      ? 'শর্তাবলী (ঐচ্ছিক)'
                      : 'Terms / Warranty (Optional)',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryBlue,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(
                    widget.isCounterOffer
                        ? (isBn
                              ? 'পাল্টা প্রস্তাব পাঠান'
                              : 'Send Counter-Offer')
                        : (isBn ? 'প্রস্তাব পাঠান' : 'Send Quote Proposal'),
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
