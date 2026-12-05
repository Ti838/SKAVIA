/// Represents a service category aligned with Supabase `categories` table
/// and SKAVIA SRS Section 3.1.C.
class CategoryModel {
  final String categoryId;
  final String? branchId;
  final String? branchCode;
  final String name;
  final String slug;
  final String iconName;
  final String description;
  final int serviceCount;
  final bool isActive;

  const CategoryModel({
    required this.categoryId,
    this.branchId,
    this.branchCode,
    required this.name,
    required this.slug,
    required this.iconName,
    this.description = '',
    this.serviceCount = 0,
    this.isActive = true,
  });

  factory CategoryModel.fromJson(Map<String, dynamic> json) {
    final branchesRaw = json['branches'];
    final branchMap = branchesRaw is Map<String, dynamic>
        ? branchesRaw
        : (branchesRaw is Map ? Map<String, dynamic>.from(branchesRaw) : null);
    return CategoryModel(
      categoryId: json['category_id']?.toString() ?? '',
      branchId: json['branch_id']?.toString(),
      branchCode:
          (json['branch_code'] as String? ?? branchMap?['code'] as String?)
              ?.toUpperCase(),
      name: json['name'] as String? ?? 'General Service',
      slug: json['slug'] as String? ?? 'general',
      iconName: json['icon_name'] as String? ?? 'handyman',
      description: json['description'] as String? ?? '',
      serviceCount: (json['service_count'] as num?)?.toInt() ?? 0,
      isActive: json['is_active'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'category_id': categoryId,
      if (branchId != null) 'branch_id': branchId,
      if (branchCode != null) 'branch_code': branchCode,
      'name': name,
      'slug': slug,
      'icon_name': iconName,
      'description': description,
      'service_count': serviceCount,
      'is_active': isActive,
    };
  }

  /// System-defined SKAVIA trade categories (SRS Section 3.1.C).
  /// Zero fabricated serviceCount metrics.
  static const List<CategoryModel> defaultCategories = [
    CategoryModel(
      categoryId: 'cat_electrical',
      branchId: 'b1111111-1111-4111-8111-111111111111',
      branchCode: 'TECH',
      name: 'Electrical & Power',
      slug: 'electrical',
      iconName: 'electric_bolt_rounded',
      description:
          'Electricians, wiring, DB boards, circuit breakers & generators.',
    ),
    CategoryModel(
      categoryId: 'cat_plumbing',
      branchId: 'b2222222-2222-4222-8222-222222222222',
      branchCode: 'HOME',
      name: 'Plumbing & Sanitary',
      slug: 'plumbing',
      iconName: 'plumbing_rounded',
      description:
          'Pipe fittings, water pumps, bathroom fittings & drainage repair.',
    ),
    CategoryModel(
      categoryId: 'cat_ac_hvac',
      branchId: 'b1111111-1111-4111-8111-111111111111',
      branchCode: 'TECH',
      name: 'AC & HVAC Cooling',
      slug: 'ac_hvac',
      iconName: 'ac_unit_rounded',
      description:
          'AC servicing, gas refill, compressor maintenance & inverter PCB repair.',
    ),
    CategoryModel(
      categoryId: 'cat_it_creative',
      branchId: 'b6666666-6666-4666-8666-666666666666',
      branchCode: 'DIGI',
      name: 'IT, Software & Creative',
      slug: 'it_software',
      iconName: 'code_rounded',
      description:
          'Network setup, CCTV security, software & technical infrastructure.',
    ),
    CategoryModel(
      categoryId: 'cat_civil_carpentry',
      branchId: 'b7777777-7777-4777-8777-777777777777',
      branchCode: 'CONS',
      name: 'Civil & Carpentry',
      slug: 'civil_carpentry',
      iconName: 'carpenter_rounded',
      description:
          'Furniture crafting, gypsum ceiling, tiles laying & masonry work.',
    ),
    CategoryModel(
      categoryId: 'cat_automotive',
      branchId: 'b5555555-5555-4555-8555-555555555555',
      branchCode: 'LOGI',
      name: 'Automotive Mechanics',
      slug: 'automotive',
      iconName: 'directions_car_rounded',
      description:
          'Car maintenance, battery check, engine tune-up & diagnostics.',
    ),
    CategoryModel(
      categoryId: 'cat_industrial',
      branchId: 'b3333333-3333-4333-8333-333333333333',
      branchCode: 'BIZ',
      name: 'Industrial Machinery',
      slug: 'industrial',
      iconName: 'precision_manufacturing_rounded',
      description:
          'Industrial PLC, boiler maintenance & heavy equipment service.',
    ),
    CategoryModel(
      categoryId: 'cat_appliance',
      branchId: 'b2222222-2222-4222-8222-222222222222',
      branchCode: 'HOME',
      name: 'Appliance & Home Care',
      slug: 'appliances',
      iconName: 'home_repair_service_rounded',
      description:
          'Refrigerator, washing machine, microwave & kitchen chimney repair.',
    ),
  ];
}
