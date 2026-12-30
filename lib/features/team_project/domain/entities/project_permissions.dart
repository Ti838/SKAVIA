/// What the signed-in person may do in one project. Mirrors the server rules
/// (row-level security and the project RPCs) so only usable buttons are shown.
class ProjectPermissions {
  final bool isClient;
  final bool isLeader;
  final bool isMember;

  /// Owner, Admin or Manager of the organization the project belongs to.
  final bool isOrgManager;

  const ProjectPermissions({
    this.isClient = false,
    this.isLeader = false,
    this.isMember = false,
    this.isOrgManager = false,
  });

  static const none = ProjectPermissions();

  /// [members] rows carry `userId` and `isLeader`.
  factory ProjectPermissions.resolve({
    required String? userId,
    required String? clientId,
    required Iterable<Map<String, dynamic>> members,
    String? orgRole,
  }) {
    if (userId == null || userId.isEmpty) return none;
    final mine = members.where((m) => m['userId'] == userId);
    return ProjectPermissions(
      isClient: clientId == userId,
      isMember: mine.isNotEmpty,
      isLeader: mine.any((m) => m['isLeader'] == true),
      isOrgManager: const ['Owner', 'Admin', 'Manager'].contains(orgRole),
    );
  }

  bool get canAddMember => isClient || isLeader;
  bool get canAssignLeader => isClient;
  bool get canManageTasks => isClient || isLeader || isOrgManager;
  bool get canSubmitWork => isMember;
  bool get canReviewWork => isClient || isLeader;
  bool get canManageMoney => isClient;
  bool get canSubmitMilestone => isLeader;
}

/// The amount offered for a new milestone: half the budget, at least 500, never
/// more than the budget.
double suggestedMilestoneAmount(double budget) {
  if (budget <= 500) return budget < 0 ? 0 : budget;
  final half = budget * 0.5;
  return half < 500 ? 500 : half;
}

/// The unpaid milestone that "Fund" pays. Its stored amount is what is charged.
Map<String, dynamic>? unpaidMilestone(List<Map<String, dynamic>> milestones) {
  for (final m in milestones) {
    final status = m['status']?.toString();
    if (status == 'Pending' || status == 'AwaitingPayment') return m;
  }
  return null;
}

/// Same rule as the `complete_project` RPC: something was paid out and no money
/// is still held.
bool canCompleteProject(String? status, List<Map<String, dynamic>> milestones) {
  if (status == 'Completed') return false;
  final states = milestones.map((m) => m['status']?.toString()).toSet();
  return states.contains('Released') &&
      !states.contains('EscrowHeld') &&
      !states.contains('Submitted') &&
      !states.contains('ClientApproved');
}
