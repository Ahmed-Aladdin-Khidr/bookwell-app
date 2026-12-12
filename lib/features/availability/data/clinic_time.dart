import 'package:timezone/data/latest.dart' as data;
import 'package:timezone/timezone.dart' as tz;

bool _initialized = false;
void _initialize() {
  if (_initialized) return;
  data.initializeTimeZones();
  _initialized = true;
}

tz.TZDateTime clinicInstant(int milliseconds, String zone) {
  _initialize();
  return tz.TZDateTime.fromMillisecondsSinceEpoch(
    tz.getLocation(zone),
    milliseconds,
  );
}

/// All real instants for a clinic wall clock: zero for a gap, two for a repeated time.
/// Never normalizes an invalid date or guesses a daylight-saving occurrence.
List<int> clinicTimeInstants({
  required int year,
  required int month,
  required int day,
  required int hour,
  required int minute,
  required String zone,
}) {
  if (year < 1 ||
      year > 9999 ||
      month < 1 ||
      month > 12 ||
      day < 1 ||
      day > 31 ||
      hour < 0 ||
      hour > 23 ||
      minute < 0 ||
      minute > 59) {
    return const [];
  }
  final wall = DateTime.utc(year, month, day, hour, minute);
  if (wall.year != year || wall.month != month || wall.day != day) {
    return const [];
  }
  try {
    _initialize();
    final location = tz.getLocation(zone), instants = <int>{};
    for (final offset
        in location.zones.map((value) => value.offset.inMilliseconds).toSet()) {
      final stamp = wall.millisecondsSinceEpoch - offset;
      final local = tz.TZDateTime.fromMillisecondsSinceEpoch(location, stamp);
      if (local.year == year &&
          local.month == month &&
          local.day == day &&
          local.hour == hour &&
          local.minute == minute &&
          local.second == 0 &&
          local.millisecond == 0) {
        instants.add(stamp);
      }
    }
    return List<int>.unmodifiable(instants.toList()..sort());
  } catch (_) {
    return const [];
  }
}

String clinicOffset(int milliseconds, String zone) {
  final offset = clinicInstant(milliseconds, zone).timeZoneOffset;
  final minutes = offset.inMinutes.abs();
  return 'UTC${offset.isNegative ? '-' : '+'}${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}';
}
