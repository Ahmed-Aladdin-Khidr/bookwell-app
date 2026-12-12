import 'package:bookwell/features/reception/data/clinic_day.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'native clinic day boundaries follow the clinic timezone rather than server/device UTC',
    () {
      final range = clinicDayWindow('2026-12-13', 'Africa/Cairo');
      expect(
        DateTime.fromMillisecondsSinceEpoch(
          range.from,
          isUtc: true,
        ).toIso8601String(),
        '2026-12-12T22:00:00.000Z',
      );
      expect(
        DateTime.fromMillisecondsSinceEpoch(
          range.until,
          isUtc: true,
        ).toIso8601String(),
        '2026-12-13T22:00:00.000Z',
      );
      expect(
        currentClinicDay(
          'Africa/Cairo',
          now: DateTime.parse('2026-12-12T23:00:00Z'),
        ),
        '2026-12-13',
      );
    },
  );
  test('native clinic days preserve spring/fall DST boundaries', () {
    final spring = clinicDayWindow('2026-03-08', 'America/New_York'),
        fall = clinicDayWindow('2026-11-01', 'America/New_York');
    expect(spring.until - spring.from, 23 * 3600000);
    expect(fall.until - fall.from, 25 * 3600000);
  });
  test(
    'native skipped clinic days fail closed and the preceding day ends at the next real local day',
    () {
      expect(
        () => clinicDayWindow('2011-12-30', 'Pacific/Apia'),
        throwsA(anything),
      );
      final prior = clinicDayWindow('2011-12-29', 'Pacific/Apia');
      expect(prior.until - prior.from, 24 * 3600000);
      for (final day in ['2026-02-30', '2026-1-5', '1960-01-01']) {
        expect(() => clinicDayWindow(day, 'Africa/Cairo'), throwsA(anything));
      }
    },
  );
}
