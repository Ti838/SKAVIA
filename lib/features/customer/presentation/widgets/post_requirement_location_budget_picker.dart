import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../app/theme/app_typography.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/localization/bilingual_text.dart';

class PostRequirementLocationBudgetPicker extends StatelessWidget {
  final TextEditingController budgetController;
  final TextEditingController locationController;

  const PostRequirementLocationBudgetPicker({
    super.key,
    required this.budgetController,
    required this.locationController,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final tokens = context.skavia;

    InputDecoration decoration(String label, String hint, IconData icon) =>
        InputDecoration(
          labelText: label,
          hintText: hint,
          prefixIcon: Icon(icon),
          filled: true,
          fillColor: tokens.subtleCardBg,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide(color: tokens.border),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide(color: tokens.border),
          ),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          context.pick('Your budget (BDT)', 'আপনার বাজেট (টাকা)'),
          style: TextStyle(
            fontFamily: AppTypography.headingFont,
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: colorScheme.onSurface,
          ),
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: budgetController,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
          ],
          decoration: decoration(
            context.pick('Budget amount', 'বাজেটের পরিমাণ'),
            context.pick(
              'Enter the amount you can pay',
              'আপনি কত টাকা দিতে পারবেন লিখুন',
            ),
            Icons.payments_outlined,
          ),
          validator: (value) {
            final amount = double.tryParse(value?.trim() ?? '');
            if (amount == null || amount <= 0) {
              return context.pick(
                'Enter your actual budget.',
                'আপনার আসল বাজেট লিখুন।',
              );
            }
            return null;
          },
        ),
        const SizedBox(height: 6),
        Text(
          context.pick(
            'This is the budget you enter for the request; it is not a SKAVIA service price or quote.',
            'এটি আপনার অনুরোধের জন্য আপনার দেওয়া বাজেট; SKAVIA-র সার্ভিসের দাম বা কোটেশন নয়।',
          ),
          style: TextStyle(fontSize: 12, color: tokens.secondaryText),
        ),
        const SizedBox(height: 18),
        Text(
          context.pick('Service location', 'সার্ভিসের জায়গা'),
          style: TextStyle(
            fontFamily: AppTypography.headingFont,
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: colorScheme.onSurface,
          ),
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: locationController,
          textCapitalization: TextCapitalization.words,
          maxLength: 250,
          decoration: decoration(
            context.pick('Address or area', 'ঠিকানা বা এলাকা'),
            context.pick(
              'Enter the real service address or area',
              'সার্ভিসের আসল ঠিকানা বা এলাকা লিখুন',
            ),
            Icons.location_on_outlined,
          ),
          validator: (value) => value == null || value.trim().isEmpty
              ? context.pick(
                  'Enter the service location.',
                  'সার্ভিসের জায়গা লিখুন।',
                )
              : null,
        ),
      ],
    );
  }
}
