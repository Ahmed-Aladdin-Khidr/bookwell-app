import 'package:bookwell/features/availability/data/clinic_time.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  List<int> resolve(int month, int day, int hour, int minute, String zone) =>
      clinicTimeInstants(
        year: 2025,
        month: month,
        day: day,
        hour: hour,
        minute: minute,
        zone: zone,
      );
  test(
    'native scheduling uses clinic wall time independently of device timezone',
    () {
      expect(resolve(1, 15, 9, 0, 'Africa/Cairo'), [
        DateTime.utc(2025, 1, 15, 7).millisecondsSinceEpoch,
      ]);
      expect(resolve(1, 15, 9, 0, 'Asia/Riyadh'), [
        DateTime.utc(2025, 1, 15, 6).millisecondsSinceEpoch,
      ]);
      expect(resolve(1, 15, 9, 0, 'Asia/Kathmandu'), [
        DateTime.utc(2025, 1, 15, 3, 15).millisecondsSinceEpoch,
      ]);
    },
  );
  test(
    'nonexistent and repeated local times never silently shift an appointment',
    () {
      expect(resolve(3, 9, 2, 30, 'America/New_York'), isEmpty);
      final repeated = resolve(11, 2, 1, 30, 'America/New_York');
      expect(repeated, [
        DateTime.utc(2025, 11, 2, 5, 30).millisecondsSinceEpoch,
        DateTime.utc(2025, 11, 2, 6, 30).millisecondsSinceEpoch,
      ]);
      expect(clinicOffset(repeated.first, 'America/New_York'), 'UTC-04:00');
      expect(clinicOffset(repeated.last, 'America/New_York'), 'UTC-05:00');
      expect(
        clinicOffset(
          resolve(1, 15, 9, 0, 'Asia/Kathmandu').single,
          'Asia/Kathmandu',
        ),
        'UTC+05:45',
      );
    },
  );
  test(
    'invalid dates, missing zones and an entirely skipped calendar day are rejected',
    () {
      expect(resolve(2, 30, 9, 0, 'UTC'), isEmpty);
      expect(resolve(1, 15, 25, 0, 'UTC'), isEmpty);
      expect(resolve(1, 15, 9, 0, 'Unknown/Zone'), isEmpty);
      expect(
        clinicTimeInstants(
          year: 2011,
          month: 12,
          day: 30,
          hour: 9,
          minute: 0,
          zone: 'Pacific/Apia',
        ),
        isEmpty,
      );
    },
  );
}
