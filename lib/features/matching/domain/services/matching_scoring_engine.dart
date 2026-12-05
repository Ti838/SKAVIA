import '../entities/match_result_entity.dart';

/// Algorithmic Matching Scoring Engine.
/// Supports both the base 4-factor SRS model `(0.40, 0.25, 0.20, 0.15)`
/// and the 5-factor Experience-weighted production model:
/// `(0.35 * S_skill) + (0.25 * S_loc) + (0.15 * S_rat) + (0.15 * S_rate) + (0.10 * S_exp)`.
class MatchingScoringEngine {
  static const double weightSkill = 0.40;
  static const double weightLocation = 0.25;
  static const double weightRating = 0.20;
  static const double weightRate = 0.15;

  static const double expModelWeightSkill = 0.35;
  static const double expModelWeightLocation = 0.25;
  static const double expModelWeightRating = 0.15;
  static const double expModelWeightRate = 0.15;
  static const double expModelWeightExperience = 0.10;

  /// Calculate granular component scores and overall weighted match score.
  /// When [experienceScore] is supplied, applies the 10% experience factor.
  static double calculateTotalScore({
    required double skillScore,
    required double locationScore,
    required double ratingScore,
    required double rateScore,
    double? experienceScore,
  }) {
    final sSkill = skillScore.clamp(0.0, 100.0);
    final sLoc = locationScore.clamp(0.0, 100.0);
    final sRat = ratingScore.clamp(0.0, 100.0);
    final sRate = rateScore.clamp(0.0, 100.0);

    final double total;
    if (experienceScore == null) {
      total =
          (sSkill * weightSkill) +
          (sLoc * weightLocation) +
          (sRat * weightRating) +
          (sRate * weightRate);
    } else {
      final sExp = experienceScore.clamp(0.0, 100.0);
      total =
          (sSkill * expModelWeightSkill) +
          (sLoc * expModelWeightLocation) +
          (sRat * expModelWeightRating) +
          (sRate * expModelWeightRate) +
          (sExp * expModelWeightExperience);
    }
    return double.parse(total.toStringAsFixed(1));
  }

  /// Evaluates field experience score (0–100) from years of experience and completed jobs.
  static double evaluateExperienceScore({
    required int yearsExperience,
    int completedJobs = 0,
  }) {
    final yrsComponent = (yearsExperience.clamp(0, 10) / 10.0) * 70.0;
    final jobsComponent = (completedJobs.clamp(0, 30) / 30.0) * 30.0;
    return (yrsComponent + jobsComponent).clamp(20.0, 100.0);
  }

  /// Evaluates location proximity between requirement location and worker location
  static double evaluateLocationScore({
    required String requirementZone,
    required String workerZone,
  }) {
    if (requirementZone.trim().toLowerCase() ==
        workerZone.trim().toLowerCase()) {
      return 100.0; // Perfect local match
    }
    if (workerZone.toLowerCase().contains('all dhaka') ||
        requirementZone.toLowerCase().contains('all dhaka')) {
      return 85.0; // Broad metropolitan coverage
    }
    // Partial neighborhood match
    final reqWords = requirementZone.toLowerCase().split(' ');
    final wrkWords = workerZone.toLowerCase().split(' ');
    for (final rw in reqWords) {
      if (rw.isNotEmpty && wrkWords.contains(rw)) {
        return 75.0;
      }
    }
    return 60.0; // Same city baseline
  }

  /// Evaluates rate alignment score relative to client's planned budget/hourly rate
  static double evaluateRateScore({
    required double expectedRate,
    required double clientBudget,
  }) {
    if (clientBudget <= 0) return 85.0; // No strict budget constraint
    if (expectedRate <= clientBudget) {
      return 100.0; // Within or below budget
    }
    final ratio = (expectedRate - clientBudget) / clientBudget;
    final score = 100.0 - (ratio * 100.0);
    return score.clamp(30.0, 100.0);
  }

  /// Evaluates rating score (5.0 scale -> 100 scale)
  static double evaluateRatingScore(double rating) {
    final clamped = rating.clamp(0.0, 5.0);
    return (clamped / 5.0) * 100.0;
  }

  /// Evaluates real skill overlap (0-100) between requirement skills and worker skills.
  static double evaluateSkillScore({
    required List<String> requiredSkills,
    required List<String> workerSkills,
    required bool isVerified,
  }) {
    final normalizedRequired = requiredSkills
        .map((s) => s.trim().toLowerCase())
        .where((s) => s.isNotEmpty)
        .toList();
    if (normalizedRequired.isEmpty) {
      return isVerified ? 95.0 : 80.0;
    }
    final normalizedWorker = workerSkills
        .map((s) => s.trim().toLowerCase())
        .where((s) => s.isNotEmpty)
        .toList();
    if (normalizedWorker.isEmpty) {
      return isVerified ? 60.0 : 45.0;
    }

    int matched = 0;
    for (final req in normalizedRequired) {
      final hit = normalizedWorker.any(
        (w) => w == req || w.contains(req) || req.contains(w),
      );
      if (hit) matched++;
    }
    final ratio = matched / normalizedRequired.length;
    final base = 35.0 + (ratio * 60.0) + (isVerified ? 5.0 : 0.0);
    return base.clamp(30.0, 100.0);
  }

  /// Scores and ranks a raw list of candidate worker profiles against a submitted requirement
  static List<MatchResultEntity> rankCandidates({
    required String requirementId,
    required String requirementZone,
    required double clientBudget,
    required List<Map<String, dynamic>> rawWorkers,
    List<String> requiredSkills = const [],
  }) {
    final matches = <MatchResultEntity>[];

    for (int i = 0; i < rawWorkers.length; i++) {
      final worker = rawWorkers[i];
      final workerLocation = worker['location']?.toString() ?? 'Dhaka';
      final workerRate = (worker['expected_rate'] as num?)?.toDouble() ?? 0.0;
      final totalReviews = (worker['total_reviews'] as num?)?.toInt() ?? 0;
      final rawRating = (worker['rating_average'] as num?)?.toDouble() ?? 0.0;
      final workerRating =
          (totalReviews > 0 || worker['rating_average'] != null)
          ? rawRating
          : 0.0;
      final isVerified =
          worker['verification_status'] == 'Verified' ||
          worker['is_verified'] == true;

      final completedJobs = (worker['completed_jobs'] as num?)?.toInt() ?? 0;
      final yearsExperience =
          (worker['years_experience'] as num?)?.toInt() ?? 0;
      final workerSkills =
          (worker['skills'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const <String>[];

      // Component scores
      final skillScore = evaluateSkillScore(
        requiredSkills: requiredSkills,
        workerSkills: workerSkills,
        isVerified: isVerified,
      );
      final locScore = evaluateLocationScore(
        requirementZone: requirementZone,
        workerZone: workerLocation,
      );
      final ratScore = evaluateRatingScore(workerRating);
      final rateScore = evaluateRateScore(
        expectedRate: workerRate,
        clientBudget: clientBudget,
      );
      final expScore = evaluateExperienceScore(
        yearsExperience: yearsExperience,
        completedJobs: completedJobs,
      );

      final totalScore = calculateTotalScore(
        skillScore: skillScore,
        locationScore: locScore,
        ratingScore: ratScore,
        rateScore: rateScore,
        experienceScore: expScore,
      );

      matches.add(
        MatchResultEntity(
          matchId: 'match_${DateTime.now().millisecondsSinceEpoch}_$i',
          requirementId: requirementId,
          workerProfileId:
              worker['worker_profile_id']?.toString() ??
              worker['user_id']?.toString() ??
              'w_$i',
          matchScore: totalScore,
          rankPosition: 0, // Will be assigned after sorting
          skillScore: skillScore,
          distanceScore: locScore,
          ratingScore: ratScore,
          rateScore: rateScore,
          experienceScore: expScore,
          workerName:
              worker['full_name']?.toString() ??
              worker['users']?['full_name']?.toString() ??
              'Specialist $i',
          avatarUrl:
              worker['avatar_url']?.toString() ??
              worker['users']?['avatar_url']?.toString(),
          tradeTitle: worker['title']?.toString() ?? 'Certified Specialist',
          location: workerLocation,
          hourlyRate: workerRate,
          rating: workerRating,
          completedJobs: completedJobs,
          yearsExperience: yearsExperience,
          isVerified: isVerified,
          skills:
              (worker['skills'] as List<dynamic>?)
                  ?.map((e) => e.toString())
                  .toList() ??
              const [],
        ),
      );
    }

    // Sort descending by matchScore
    matches.sort((a, b) => b.matchScore.compareTo(a.matchScore));

    // Assign rank positions
    return List.generate(matches.length, (index) {
      final item = matches[index];
      return MatchResultEntity(
        matchId: item.matchId,
        requirementId: item.requirementId,
        workerProfileId: item.workerProfileId,
        matchScore: item.matchScore,
        rankPosition: index + 1,
        skillScore: item.skillScore,
        distanceScore: item.distanceScore,
        ratingScore: item.ratingScore,
        rateScore: item.rateScore,
        experienceScore: item.experienceScore,
        workerName: item.workerName,
        avatarUrl: item.avatarUrl,
        tradeTitle: item.tradeTitle,
        location: item.location,
        hourlyRate: item.hourlyRate,
        rating: item.rating,
        completedJobs: item.completedJobs,
        yearsExperience: item.yearsExperience,
        isVerified: item.isVerified,
        skills: item.skills,
      );
    });
  }
}
