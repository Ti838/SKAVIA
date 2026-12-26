import '../../../../core/utils/supabase_guard.dart';
import '../../../../core/utils/user_error_text.dart';
import '../../../../core/utils/uuid_util.dart';

class SavedWorker {
  final String workerProfileId;
  final String name;
  final String title;
  final String avatarUrl;
  final String area;
  final double rating;
  final int reviews;
  final double hourlyRate;
  final int years;
  final bool isVerified;

  const SavedWorker({
    required this.workerProfileId,
    required this.name,
    this.title = '',
    this.avatarUrl = '',
    this.area = '',
    this.rating = 0,
    this.reviews = 0,
    this.hourlyRate = 0,
    this.years = 0,
    this.isVerified = false,
  });
}

/// The specialists a person has saved. Only they can see the list.
class SavedWorkersDataSource {
  const SavedWorkersDataSource();

  Future<bool> isSaved(String workerProfileId) async {
    final client = tryGetSupabaseClient();
    if (client == null ||
        currentAppUserId() == null ||
        !UuidUtil.isValidUuid(workerProfileId)) {
      return false;
    }
    final row = await client
        .from('saved_workers')
        .select('worker_profile_id')
        .eq('worker_profile_id', workerProfileId)
        .maybeSingle();
    return row != null;
  }

  Future<void> setSaved(String workerProfileId, bool saved) async {
    final client = tryGetSupabaseClient();
    final uid = currentAppUserId();
    if (client == null || uid == null) {
      throw const UserFacingException('Check your connection and try again.');
    }
    final row = {'user_id': uid, 'worker_profile_id': workerProfileId};
    if (saved) {
      await client
          .from('saved_workers')
          .upsert(
            row,
            onConflict: 'user_id,worker_profile_id',
            ignoreDuplicates: true,
          );
    } else {
      await client.from('saved_workers').delete().match(row);
    }
  }

  Future<List<SavedWorker>> fetchAll() async {
    final client = tryGetSupabaseClient();
    if (client == null || currentAppUserId() == null) {
      throw const UserFacingException('Check your connection and try again.');
    }
    final rows = await client
        .from('saved_workers')
        .select(
          'worker_profile_id, created_at, worker_profiles(title, working_area, '
          'expected_rate, years_experience, verification_status, rating_average, '
          'total_reviews, users(full_name, avatar_url))',
        )
        .order('created_at', ascending: false);
    return [
      for (final row in rows)
        if (row['worker_profiles'] case final Map worker)
          SavedWorker(
            workerProfileId: row['worker_profile_id'].toString(),
            name:
                (worker['users'] as Map?)?['full_name']?.toString() ??
                'Specialist',
            title: worker['title']?.toString() ?? '',
            avatarUrl:
                (worker['users'] as Map?)?['avatar_url']?.toString() ?? '',
            area: worker['working_area']?.toString() ?? '',
            rating: (worker['rating_average'] as num?)?.toDouble() ?? 0,
            reviews: (worker['total_reviews'] as num?)?.toInt() ?? 0,
            hourlyRate: (worker['expected_rate'] as num?)?.toDouble() ?? 0,
            years: (worker['years_experience'] as num?)?.toInt() ?? 0,
            isVerified:
                worker['verification_status']?.toString().toLowerCase() ==
                'verified',
          ),
    ];
  }
}
