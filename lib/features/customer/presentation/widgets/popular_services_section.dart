import 'package:flutter/material.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../data/datasources/catalog_remote_datasource.dart';
import '../../data/models/category_model.dart';

/// Shows categories that currently contain at least one published service.
class PopularServicesSection extends StatefulWidget {
  final VoidCallback? onSeeAll;

  const PopularServicesSection({super.key, this.onSeeAll});

  @override
  State<PopularServicesSection> createState() => _PopularServicesSectionState();
}

class _PopularServicesSectionState extends State<PopularServicesSection> {
  List<CategoryModel> _categories = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadPublishedCategories();
  }

  Future<void> _loadPublishedCategories() async {
    try {
      final source = CatalogRemoteDataSource();
      final categories = await source.getCategories();
      if (categories.isEmpty) {
        if (mounted) setState(() => _loading = false);
        return;
      }
      final services = await source.getServices(
        allowedCategoryIds: categories
            .map((category) => category.categoryId)
            .toList(),
      );
      final activeIds = services.map((service) => service.categoryId).toSet();
      if (!mounted) return;
      setState(() {
        _categories = categories
            .where((category) => activeIds.contains(category.categoryId))
            .take(4)
            .toList();
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  IconData _iconFor(String name) {
    switch (name.toLowerCase()) {
      case 'electric_bolt_rounded':
        return Icons.electric_bolt_rounded;
      case 'plumbing_rounded':
        return Icons.plumbing_rounded;
      case 'ac_unit_rounded':
        return Icons.ac_unit_rounded;
      case 'carpenter_rounded':
        return Icons.carpenter_rounded;
      case 'code_rounded':
        return Icons.code_rounded;
      default:
        return Icons.home_repair_service_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isBn = context.isBengali;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                isBn
                    ? 'প্রকাশিত সার্ভিস ক্যাটাগরি'
                    : 'Published service categories',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: colorScheme.onSurface,
                ),
              ),
            ),
            TextButton(
              onPressed:
                  widget.onSeeAll ??
                  () => Navigator.pushNamed(context, AppRoutes.categoryCatalog),
              child: Text(
                isBn ? 'সব দেখুন' : 'See all',
                style: TextStyle(
                  color: colorScheme.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (_loading)
          const LinearProgressIndicator(minHeight: 2)
        else if (_categories.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainerHighest.withValues(
                alpha: 0.45,
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(
              isBn
                  ? 'এখনো কোনো সার্ভিস প্রকাশিত হয়নি।'
                  : 'No services are published yet.',
              style: TextStyle(color: colorScheme.onSurfaceVariant),
            ),
          )
        else
          LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth < 330 || textScale > 1.3
                  ? 2
                  : 4;
              return Wrap(
                spacing: 10,
                runSpacing: 12,
                children: List.generate(_categories.length, (index) {
                  final category = _categories[index];
                  final color = [
                    const Color(0xFF2563EB),
                    const Color(0xFF16A34A),
                    const Color(0xFFEF4444),
                    const Color(0xFF9333EA),
                  ][index % 4];
                  return SizedBox(
                    width:
                        (constraints.maxWidth - (10 * (columns - 1))) / columns,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () => Navigator.pushNamed(
                        context,
                        AppRoutes.categoryCatalog,
                        arguments: {'categoryId': category.categoryId},
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Column(
                          children: [
                            Container(
                              width: 58,
                              height: 58,
                              decoration: BoxDecoration(
                                color: color.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Icon(
                                _iconFor(category.iconName),
                                color: color,
                                size: 28,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              category.name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: colorScheme.onSurface,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
              );
            },
          ),
      ],
    );
  }
}
