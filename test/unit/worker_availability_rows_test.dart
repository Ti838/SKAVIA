import 'package:flutter_test/flutter_test.dart';
import 'package:skavia/features/worker/data/datasources/worker_profile_remote_datasource.dart';

void main() {
  test('availability is stored as day numbers and read back as names', () {
    final rows = WorkerProfileRemoteDataSource.buildSlotRows(
      workerProfileId: 'wp',
      days: {'Saturday': true, 'Sunday': true, 'Friday': false},
      slots: {
        'Morning (08:00 AM – 12:00 PM)': true,
        'Evening (05:00 PM – 09:00 PM)': false,
      },
    );

    expect(rows.map((r) => r['day_of_week']), [6, 0]);
    expect(rows.first['start_time'], '08:00:00');
    expect(
      WorkerProfileRemoteDataSource.slotsWithDayNames(
        rows,
      ).map((r) => r['day_of_week']),
      ['Saturday', 'Sunday'],
    );
  });
}
