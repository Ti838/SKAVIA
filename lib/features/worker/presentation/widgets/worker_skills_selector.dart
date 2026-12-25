import 'package:flutter/material.dart';

import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/localization/bilingual_text.dart';
import '../../../../core/utils/formatters.dart';

/// Multi-select trade skill chip picker wired to PostgreSQL `skills` + `worker_skills` (`FR-B02`, `FR-C05`).
class WorkerSkillsSelector extends StatelessWidget {
  final List<Map<String, dynamic>> availableSkills;
  final Set<String> selectedSkillIds;
  final ValueChanged<String> onToggleSkill;
  final bool isLoading;

  const WorkerSkillsSelector({
    super.key,
    required this.availableSkills,
    required this.selectedSkillIds,
    required this.onToggleSkill,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.skavia;
    final colorScheme = context.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                context.pick('Verified Trade Skills', 'যাচাইকৃত কাজের দক্ষতা'),
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: colorScheme.onSurface,
                ),
              ),
            ),
            Text(
              context.pick(
                '${selectedSkillIds.length} selected',
                '${Formatters.toBengaliDigits(selectedSkillIds.length)}টি বাছাই করা হয়েছে',
              ),
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: tokens.brandAccent,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (isLoading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: LinearProgressIndicator(minHeight: 2),
          )
        else if (availableSkills.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: tokens.subtleCardBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: tokens.border),
            ),
            child: Text(
              context.pick(
                'Connect to Supabase to load trade skill tags for your category.',
                'আপনার বিভাগের দক্ষতা দেখতে ইন্টারনেটে যুক্ত হোন।',
              ),
              style: TextStyle(fontSize: 12, color: tokens.secondaryText),
            ),
          )
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: availableSkills.map((skill) {
              final id = skill['skill_id']?.toString() ?? '';
              final name = skill['name']?.toString() ?? 'Skill';
              final selected = selectedSkillIds.contains(id);

              return FilterChip(
                label: Text(name),
                selected: selected,
                selectedColor: tokens.softBlueBg,
                checkmarkColor: tokens.brandAccent,
                side: BorderSide(
                  color: selected ? tokens.brandAccent : tokens.border,
                ),
                labelStyle: TextStyle(
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? tokens.brandAccent : colorScheme.onSurface,
                ),
                onSelected: (_) => onToggleSkill(id),
              );
            }).toList(),
          ),
      ],
    );
  }
}
