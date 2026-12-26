import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:skavia/core/services/location_service.dart';
import 'package:skavia/core/services/notification_service.dart';
import 'package:skavia/core/services/presence_service.dart';

void main() {
  group('the sound fits the notification', () {
    const expected = {
      'booking_requested': NotificationSoundType.urgent,
      'job_bid': NotificationSoundType.urgent,
      'chat': NotificationSoundType.message,
      'quote_proposal': NotificationSoundType.message,
      'job_completed': NotificationSoundType.completed,
      'escrow_released': NotificationSoundType.completed,
      'refund_issued': NotificationSoundType.completed,
      'booking_update': NotificationSoundType.general,
      '': NotificationSoundType.general,
    };
    expected.forEach((type, sound) {
      test('"$type"', () => expect(notificationSoundFor(type), sound));
    });
  });

  test('release builds keep every sound the app names', () {
    final keep = File('android/app/src/main/res/raw/keep.xml')
        .readAsStringSync();
    for (final sound in const [
      NotificationService.customSoundResource,
      NotificationService.customSoundUrgent,
      NotificationService.customSoundMessage,
      NotificationService.customSoundCompleted,
    ]) {
      expect(keep, contains('@raw/$sound'));
      expect(
        File('android/app/src/main/res/raw/$sound.wav').existsSync(),
        isTrue,
      );
    }
  });

  group('the place shown is where the person is', () {
    test('a known Dhaka area', () {
      final place = LocationService.describeAddress({
        'suburb': 'Dhanmondi',
        'city': 'Dhaka',
      });
      expect(place['zone'], 'Dhanmondi');
      expect(place['formatted'], 'Dhanmondi, Dhaka');
    });

    test('another city is not called Dhaka', () {
      final place = LocationService.describeAddress({
        'suburb': 'Agrabad',
        'city': 'Chattogram',
      });
      expect(place['zone'], 'Agrabad');
      expect(place['formatted'], 'Agrabad, Chattogram');
    });

    test('a town without areas', () {
      final place = LocationService.describeAddress({'town': 'Savar'});
      expect(place['zone'], 'Savar');
      expect(place['formatted'], 'Savar, Bangladesh');
    });
  });

  test('someone whose app closed does not stay online', () {
    final now = DateTime.utc(2026, 12, 26, 12);
    UserPresenceStatus after(Duration silence) => UserPresenceSnapshot(
      userId: 'u',
      status: UserPresenceStatus.online,
      lastSeenAt: now.subtract(silence),
    ).effectiveStatus(now: now);

    expect(after(const Duration(seconds: 40)), UserPresenceStatus.online);
    expect(after(const Duration(minutes: 2)), UserPresenceStatus.offline);
    expect(
      PresenceService.recheckInterval,
      lessThan(UserPresenceSnapshot.staleThreshold),
    );
  });
}
