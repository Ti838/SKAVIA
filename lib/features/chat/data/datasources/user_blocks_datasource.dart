import '../../../../core/utils/supabase_guard.dart';
import '../../../../core/utils/user_error_text.dart';

class BlockedUser {
  final String id;
  final String name;
  final String? avatarUrl;

  const BlockedUser({required this.id, required this.name, this.avatarUrl});
}

/// People the signed-in person has blocked. The database refuses messages in
/// both directions and does not tell the blocked person.
class UserBlocksDataSource {
  const UserBlocksDataSource();

  Future<bool> isBlocked(String userId) async {
    final client = tryGetSupabaseClient();
    if (client == null || currentAppUserId() == null || userId.isEmpty) {
      return false;
    }
    final row = await client
        .from('user_blocks')
        .select('blocked_id')
        .eq('blocked_id', userId)
        .maybeSingle();
    return row != null;
  }

  Future<void> setBlocked(String userId, bool blocked) async {
    final client = tryGetSupabaseClient();
    final uid = currentAppUserId();
    if (client == null || uid == null) {
      throw const UserFacingException('Check your connection and try again.');
    }
    final row = {'blocker_id': uid, 'blocked_id': userId};
    if (blocked) {
      await client
          .from('user_blocks')
          .upsert(
            row,
            onConflict: 'blocker_id,blocked_id',
            ignoreDuplicates: true,
          );
    } else {
      await client.from('user_blocks').delete().match(row);
    }
  }

  Future<List<BlockedUser>> fetchAll() async {
    final client = tryGetSupabaseClient();
    if (client == null || currentAppUserId() == null) {
      throw const UserFacingException('Check your connection and try again.');
    }
    final rows = await client
        .from('user_blocks')
        .select('blocked_id, created_at')
        .order('created_at', ascending: false);
    final ids = [for (final row in rows) row['blocked_id'].toString()];
    if (ids.isEmpty) return const [];
    final people = await client
        .from('users')
        .select('user_id, full_name, avatar_url')
        .inFilter('user_id', ids);
    final byId = {for (final p in people) p['user_id'].toString(): p};
    return [
      for (final id in ids)
        BlockedUser(
          id: id,
          name: byId[id]?['full_name']?.toString() ?? 'Member',
          avatarUrl: byId[id]?['avatar_url']?.toString(),
        ),
    ];
  }
}
