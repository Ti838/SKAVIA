import '../../../core/constants/app_constants.dart';
import '../../../core/storage/local_cache_service.dart';
import '../../../shared/enums/app_role_mode.dart';
import '../../navigation/data/models/dashboard_stats_models.dart';

/// Rules that keep worker posts, client requests and bidding apart. One account
/// switches between modes, so all of them share the `requirements` table.
class RequirementPostRules {
  const RequirementPostRules._();

  /// Title prefix of a post made as a worker. It is not a client request.
  static const String updatePrefix = '[Update] ';

  /// SQL LIKE pattern matching [updatePrefix] titles, for `.not(..)` filters.
  static const String updateTitlePattern = '$updatePrefix%';

  /// Whether the signed-in account is currently using the app as a worker.
  static bool isWorkerMode(String? userId) {
    if (userId == null || userId.isEmpty) return false;
    const key = AppConstants.userModeStorageKey;
    final mode =
        LocalCacheService.instance.get('${key}_$userId') ??
        LocalCacheService.instance.get(key);
    return AuthorizedRoleSummary.resolveAppRoleMode(mode?.toString()) ==
        AppRoleMode.worker;
  }

  /// Workers may bid on other people's requests, never on their own posts or
  /// on another worker's professional update.
  static bool canBid({
    required bool isWorkerMode,
    required String? userId,
    required String? submittedBy,
    required String postType,
  }) {
    if (!isWorkerMode || userId == null || userId.isEmpty) return false;
    return submittedBy != userId && postType != 'Professional Update';
  }
}
