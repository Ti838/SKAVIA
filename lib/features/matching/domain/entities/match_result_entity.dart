import 'package:flutter/foundation.dart';

/// Domain Entity representing the calculated algorithmic match result
/// between a Customer Requirement and a candidate Worker.
/// Aligned with SRS Section 3.1.G (FR-G01 - FR-G04) and table `match_results`.
@immutable
class MatchResultEntity {
  final String matchId;
  final String requirementId;
  final String workerProfileId;
  final double matchScore; // Overall score (0.00 - 100.00)
  final int rankPosition; // 1, 2, 3...
  final double
  skillScore; // 0 - 100 (Weight: 35% with experience, 40% baseline)
  final double distanceScore; // 0 - 100 (Weight: 25%)
  final double
  ratingScore; // 0 - 100 (Weight: 15% with experience, 20% baseline)
  final double rateScore; // 0 - 100 (Weight: 15%)
  final double experienceScore; // 0 - 100 (Weight: 10%)

  // Flattened candidate profile metadata for rich UI representation
  final String workerName;
  final String? avatarUrl;
  final String tradeTitle;
  final String location;
  final double hourlyRate;
  final double rating;
  final int completedJobs;
  final int yearsExperience;
  final bool isVerified;
  final List<String> skills;

  const MatchResultEntity({
    required this.matchId,
    required this.requirementId,
    required this.workerProfileId,
    required this.matchScore,
    required this.rankPosition,
    this.skillScore = 0.0,
    this.distanceScore = 0.0,
    this.ratingScore = 0.0,
    this.rateScore = 0.0,
    this.experienceScore = 0.0,
    required this.workerName,
    this.avatarUrl,
    required this.tradeTitle,
    required this.location,
    required this.hourlyRate,
    this.rating = 0.0,
    this.completedJobs = 0,
    this.yearsExperience = 0,
    this.isVerified = false,
    this.skills = const [],
  });

  factory MatchResultEntity.fromMap(Map<String, dynamic> map) {
    final totalReviews = (map['total_reviews'] as num?)?.toInt();
    final rawRating = (map['rating_average'] as num?)?.toDouble() ?? 0.0;
    final safeRating = (totalReviews != null && totalReviews == 0)
        ? 0.0
        : rawRating;
    return MatchResultEntity(
      matchId: map['match_id']?.toString() ?? '',
      requirementId: map['requirement_id']?.toString() ?? '',
      workerProfileId: map['worker_profile_id']?.toString() ?? '',
      matchScore: (map['match_score'] as num?)?.toDouble() ?? 0.0,
      rankPosition: (map['rank_position'] as num?)?.toInt() ?? 1,
      skillScore: (map['skill_score'] as num?)?.toDouble() ?? 0.0,
      distanceScore: (map['distance_score'] as num?)?.toDouble() ?? 0.0,
      ratingScore: (map['rating_score'] as num?)?.toDouble() ?? 0.0,
      rateScore: (map['rate_score'] as num?)?.toDouble() ?? 0.0,
      experienceScore: (map['experience_score'] as num?)?.toDouble() ?? 0.0,
      workerName: map['worker_name']?.toString() ?? 'Specialist',
      avatarUrl: map['avatar_url']?.toString(),
      tradeTitle: map['trade_title']?.toString() ?? 'Specialist',
      location: map['location']?.toString() ?? 'Dhaka',
      hourlyRate: (map['hourly_rate'] as num?)?.toDouble() ?? 0.0,
      rating: safeRating,
      completedJobs: (map['completed_jobs'] as num?)?.toInt() ?? 0,
      yearsExperience: (map['years_experience'] as num?)?.toInt() ?? 0,
      isVerified:
          map['is_verified'] == true ||
          map['verification_status']?.toString().toLowerCase() == 'verified',
      skills:
          (map['skills'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'match_id': matchId,
      'requirement_id': requirementId,
      'worker_profile_id': workerProfileId,
      'match_score': matchScore,
      'rank_position': rankPosition,
      'skill_score': skillScore,
      'distance_score': distanceScore,
      'rating_score': ratingScore,
      'rate_score': rateScore,
      'experience_score': experienceScore,
      'worker_name': workerName,
      'trade_title': tradeTitle,
      'location': location,
      'hourly_rate': hourlyRate,
      'rating_average': rating,
      'completed_jobs': completedJobs,
      'years_experience': yearsExperience,
      'is_verified': isVerified,
    };
  }
}
