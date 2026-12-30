/// Live specialist discovery record returned by filtered catalog search (`FR-D01`–`FR-D05`).
class SpecialistSearchResult {
  final String workerProfileId;
  final String userId;
  final String fullName;
  final String avatarUrl;
  final String title;
  final String bio;
  final String workingArea;
  final String? branchId;
  final String? branchCode;
  final String? branchName;
  final String? categoryId;
  final String? categoryName;
  final double expectedRate;
  final double ratingAverage;
  final int totalReviews;
  final int completedJobs;
  final int experienceYears;
  final bool isVerified;
  final bool isAvailable;
  final bool acceptsUrgentJobs;
  final List<String> skills;

  const SpecialistSearchResult({
    required this.workerProfileId,
    required this.userId,
    required this.fullName,
    this.avatarUrl = '',
    required this.title,
    this.bio = '',
    this.workingArea = 'Dhaka',
    this.branchId,
    this.branchCode,
    this.branchName,
    this.categoryId,
    this.categoryName,
    this.expectedRate = 0.0,
    this.ratingAverage = 0.0,
    this.totalReviews = 0,
    this.completedJobs = 0,
    this.experienceYears = 0,
    this.isVerified = false,
    this.isAvailable = false,
    this.acceptsUrgentJobs = false,
    this.skills = const [],
  });
}
