import 'package:flutter/material.dart';

import '../../../../shared/widgets/app_text_field.dart';
import '../../../../core/localization/bilingual_text.dart';

/// Corporate Account Classification and Trade Details for EditDetailedProfileScreen.
class ProfileCorporateDetailsSection extends StatelessWidget {
  final String customerType;
  final TextEditingController companyNameController;
  final TextEditingController tradeLicenseController;
  final TextEditingController billingAddressController;
  final ValueChanged<String> onCustomerTypeChanged;
  final VoidCallback onFieldChanged;

  const ProfileCorporateDetailsSection({
    super.key,
    required this.customerType,
    required this.companyNameController,
    required this.tradeLicenseController,
    required this.billingAddressController,
    required this.onCustomerTypeChanged,
    required this.onFieldChanged,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          context.pick('Account Classification', 'অ্যাকাউন্টের ধরন'),
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: colorScheme.onSurface,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: ['Individual', 'Business Client', 'Organization'].map((
            type,
          ) {
            final selected = customerType == type;
            return ChoiceChip(
              label: Text(context.localized(type)),
              selected: selected,
              onSelected: (v) {
                if (v) onCustomerTypeChanged(type);
              },
            );
          }).toList(),
        ),
        if (customerType != 'Individual') ...[
          const SizedBox(height: 14),
          AppTextField(
            controller: companyNameController,
            label: context.pick('$customerType Name', 'প্রতিষ্ঠানের নাম'),
            hint: context.pick(
              'Registered legal company or organization name',
              'নিবন্ধিত কোম্পানি বা প্রতিষ্ঠানের নাম',
            ),
            prefixIcon: const Icon(Icons.business_outlined),
            onChanged: (_) => onFieldChanged(),
            validator: (val) => val == null || val.trim().length < 2
                ? context.pick(
                    'Enter organization name for corporate billing',
                    'বিলের জন্য প্রতিষ্ঠানের নাম লিখুন',
                  )
                : null,
          ),
          const SizedBox(height: 12),
          AppTextField(
            controller: tradeLicenseController,
            label: context.pick(
              'Trade License / Registration No.',
              'ট্রেড লাইসেন্স / নিবন্ধন নম্বর',
            ),
            hint: context.pick(
              'e.g. TRAD/DSCC/012345',
              'যেমন: TRAD/DSCC/012345',
            ),
            prefixIcon: const Icon(Icons.badge_outlined),
            onChanged: (_) => onFieldChanged(),
          ),
          const SizedBox(height: 12),
          AppTextField(
            controller: billingAddressController,
            label: context.pick(
              'Corporate Billing Address',
              'প্রতিষ্ঠানের বিলের ঠিকানা',
            ),
            hint: context.pick(
              'Address to show on receipts',
              'রসিদে যে ঠিকানা দেখাবে',
            ),
            prefixIcon: const Icon(Icons.receipt_long_outlined),
            maxLines: 2,
            onChanged: (_) => onFieldChanged(),
          ),
        ],
      ],
    );
  }
}
