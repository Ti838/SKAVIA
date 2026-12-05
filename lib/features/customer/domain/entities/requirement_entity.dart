/// Domain entity representing a customer's job/service requirement.
class RequirementEntity {
  final String requirementId;
  final String clientId;
  final String title;
  final String description;
  final String categoryId;
  final String location;
  final double budget;
  final String
  status; // 'Open', 'Assigned', 'In Progress', 'Completed', 'Cancelled'
  final String urgency;
  final DateTime? requiredDate;
  final DateTime createdAt;
  final bool isComplexProject;
  final List<String> attachmentUrls;
  final List<String> skillNames;

  const RequirementEntity({
    required this.requirementId,
    required this.clientId,
    required this.title,
    required this.description,
    required this.categoryId,
    required this.location,
    required this.budget,
    this.status = 'Open',
    this.urgency = 'Medium',
    this.requiredDate,
    required this.createdAt,
    this.isComplexProject = false,
    this.attachmentUrls = const [],
    this.skillNames = const [],
  });

  RequirementEntity copyWith({
    String? requirementId,
    String? clientId,
    String? title,
    String? description,
    String? categoryId,
    String? location,
    double? budget,
    String? status,
    String? urgency,
    DateTime? requiredDate,
    DateTime? createdAt,
    bool? isComplexProject,
    List<String>? attachmentUrls,
    List<String>? skillNames,
  }) {
    return RequirementEntity(
      requirementId: requirementId ?? this.requirementId,
      clientId: clientId ?? this.clientId,
      title: title ?? this.title,
      description: description ?? this.description,
      categoryId: categoryId ?? this.categoryId,
      location: location ?? this.location,
      budget: budget ?? this.budget,
      status: status ?? this.status,
      urgency: urgency ?? this.urgency,
      requiredDate: requiredDate ?? this.requiredDate,
      createdAt: createdAt ?? this.createdAt,
      isComplexProject: isComplexProject ?? this.isComplexProject,
      attachmentUrls: attachmentUrls ?? this.attachmentUrls,
      skillNames: skillNames ?? this.skillNames,
    );
  }
}
