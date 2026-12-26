/// Canonical parent Specialization Branch aligned with PostgreSQL `branches`
/// and SKAVIA SRS / Phase 1 Decision 4 (8 Branches Taxonomy).
class BranchModel {
  final String branchId;
  final String name;
  final String code;
  final String description;
  final bool isActive;

  const BranchModel({
    required this.branchId,
    required this.name,
    required this.code,
    this.description = '',
    this.isActive = true,
  });

  factory BranchModel.fromJson(Map<String, dynamic> json) {
    return BranchModel(
      branchId: json['branch_id']?.toString() ?? '',
      name: json['name'] as String? ?? 'SKAVIA Branch',
      code: ((json['code'] as String? ?? 'TECH').trim().toUpperCase() == 'CORP'
          ? 'BIZ'
          : (json['code'] as String? ?? 'TECH').trim().toUpperCase()),
      description: json['description'] as String? ?? '',
      isActive: json['is_active'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toJson() => {
    'branch_id': branchId,
    'name': name,
    'code': code,
    'description': description,
    'is_active': isActive,
  };

  /// Canonical 8 Specialization Branches seeded in Supabase schema part 10.
  static const List<BranchModel> defaultBranches = [
    BranchModel(
      branchId: 'b2222222-2222-4222-8222-222222222222',
      name: 'SKAVIA Home',
      code: 'HOME',
      description: 'Sanitary, Plumbing, Painting & Carpentry',
    ),
    BranchModel(
      branchId: 'b1111111-1111-4111-8111-111111111111',
      name: 'SKAVIA Technical',
      code: 'TECH',
      description: 'Electrical, HVAC, Networking & Electronics',
    ),
    BranchModel(
      branchId: 'b4444444-4444-4444-8444-444444444444',
      name: 'SKAVIA Agriculture',
      code: 'AGRI',
      description: 'Drip irrigation & agricultural pump automation',
    ),
    BranchModel(
      branchId: 'b5555555-5555-4555-8555-555555555555',
      name: 'SKAVIA Logistics',
      code: 'LOGI',
      description: 'Trade equipment transport & dispatch',
    ),
    BranchModel(
      branchId: 'b6666666-6666-4666-8666-666666666666',
      name: 'SKAVIA Digital',
      code: 'DIGI',
      description: 'Structured cabling, PoE CCTV & POS networking',
    ),
    BranchModel(
      branchId: 'b3333333-3333-4333-8333-333333333333',
      name: 'SKAVIA Business',
      code: 'BIZ',
      description: 'Turnkey commercial fit-outs & enterprise SLAs',
    ),
    BranchModel(
      branchId: 'b7777777-7777-4777-8777-777777777777',
      name: 'SKAVIA Construction',
      code: 'CONS',
      description: 'Civil renovation, masonry & gypsum partitions',
    ),
    BranchModel(
      branchId: 'b8888888-8888-4888-8888-888888888888',
      name: 'SKAVIA Events',
      code: 'EVNT',
      description: 'Staging, AV rigging & high-voltage event power',
    ),
  ];
}
