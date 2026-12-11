import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../app/theme/app_typography.dart';
import '../../../../core/extensions/context_extensions.dart';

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
          'Your budget (BDT)',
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
            'Budget amount',
            'Enter the amount you can pay',
            Icons.payments_outlined,
          ),
          validator: (value) {
            final amount = double.tryParse(value?.trim() ?? '');
            if (amount == null || amount <= 0) {
              return 'Enter your actual budget.';
            }
            return null;
          },
        ),
        const SizedBox(height: 6),
        Text(
          'This is the budget you enter for the request; it is not a SKAVIA service price or quote.',
          style: TextStyle(fontSize: 12, color: tokens.secondaryText),
        ),
        const SizedBox(height: 18),
        Text(
          'Service location',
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
            'Address or area',
            'Enter the real service address or area',
            Icons.location_on_outlined,
          ),
          validator: (value) => value == null || value.trim().isEmpty
              ? 'Enter the service location.'
              : null,
        ),
      ],
    );
  }
}
