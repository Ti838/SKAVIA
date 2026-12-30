part of 'worker_profile_remote_datasource.dart';

/// Weekly working hours.
mixin _WorkerProfileRemoteDataSourceAvailability
    on _WorkerProfileRemoteDataSourceBase {
  Future<Map<String, dynamic>> fetchAvailabilitySchedule(String userId) async {
    final client = _supabase;
    if (client != null && userId.isNotEmpty) {
      try {
        final wp = await client
            .from(DatabaseTables.workerProfiles)
            .select()
            .eq('user_id', userId)
            .maybeSingle();

        if (wp != null) {
          final wpId = wp['worker_profile_id']?.toString();
          final slotRows = wpId != null
              ? await client
                    .from(DatabaseTables.availabilitySlots)
                    .select('day_of_week, start_time, end_time')
                    .eq('worker_profile_id', wpId)
              : const <dynamic>[];

          return {
            'available': wp['is_available'] ?? true,
            'emergency': ?wp['accepts_urgent_jobs'],
            'slots': WorkerProfileRemoteDataSource.slotsWithDayNames(slotRows),
          };
        }
      } catch (e) {
        debugPrint(
          '[WorkerProfileRemoteDataSource] Availability fetch notice: $e',
        );
      }
    }

    final cached = LocalCacheService.instance.get(
      WorkerProfileRemoteDataSource._availabilityCacheKey(userId),
    );
    if (cached is Map) {
      return Map<String, dynamic>.from(cached);
    }
    return const {};
  }

  Future<void> saveAvailabilitySchedule({
    required String userId,
    required bool isAvailable,
    required bool emergencyEnabled,
    required Map<String, bool> days,
    required Map<String, bool> slots,
  }) async {
    if (userId.isNotEmpty) {
      LocalCacheService.instance.put(
        WorkerProfileRemoteDataSource._availabilityCacheKey(userId),
        {
          'available': isAvailable,
          'emergency': emergencyEnabled,
          'days': days,
          'slots': slots,
        },
      );
    }

    final client = _supabase;
    if (client == null || userId.isEmpty) return;

    final wpId = await ensureWorkerProfileId(userId);
    if (wpId == null) return;

    await client
        .from(DatabaseTables.workerProfiles)
        .update({
          'is_available': isAvailable,
          'updated_at': DateTime.now().toIso8601String(),
        })
        .eq('worker_profile_id', wpId);

    // Replace unbooked weekly slot templates cleanly without touching active booked slots
    await client
        .from(DatabaseTables.availabilitySlots)
        .delete()
        .eq('worker_profile_id', wpId)
        .eq('is_booked', false);

    final insertRows = WorkerProfileRemoteDataSource.buildSlotRows(
      workerProfileId: wpId,
      days: days,
      slots: slots,
    );

    if (insertRows.isNotEmpty) {
      await client.from(DatabaseTables.availabilitySlots).insert(insertRows);
    }

    // Saved last: a failure here is reported without losing the schedule.
    await client
        .from(DatabaseTables.workerProfiles)
        .update({'accepts_urgent_jobs': emergencyEnabled})
        .eq('worker_profile_id', wpId);
  }
}
