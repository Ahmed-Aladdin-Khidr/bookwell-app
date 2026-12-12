import 'package:timezone/timezone.dart' as tz;
import '../../availability/data/clinic_time.dart';

String clinicCalendarDate(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
String currentClinicDay(String zone, {DateTime? now}) => clinicCalendarDate(
  clinicInstant((now ?? DateTime.now()).millisecondsSinceEpoch, zone),
);
typedef ClinicDayWindow = ({int from, int until});

int _dayStart(DateTime day, String zone, {bool allowSkipped = false}) {
  clinicInstant(
    DateTime.now().millisecondsSinceEpoch,
    zone,
  ); // Initialize the shared pinned timezone database.
  final instants = clinicTimeInstants(
    year: day.year,
    month: day.month,
    day: day.day,
    hour: 0,
    minute: 0,
    zone: zone,
  );
  if (instants.isNotEmpty) return instants.reduce((a, b) => a < b ? a : b);
  final local = tz.TZDateTime(
    tz.getLocation(zone),
    day.year,
    day.month,
    day.day,
  );
  if (!allowSkipped && clinicCalendarDate(local) != clinicCalendarDate(day)) {
    throw const FormatException('invalid_clinic_day');
  }
  return local.millisecondsSinceEpoch;
}

ClinicDayWindow clinicDayWindow(String day, String zone) {
  if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(day)) {
    throw const FormatException('invalid_clinic_day');
  }
  final date = DateTime.parse('${day}T00:00:00Z');
  if (clinicCalendarDate(date) != day) {
    throw const FormatException('invalid_clinic_day');
  }
  final from = _dayStart(date, zone),
      until = _dayStart(
        date.add(const Duration(days: 1)),
        zone,
        allowSkipped: true,
      );
  if (from < 1 || until <= from || until - from > 7 * 86400000) {
    throw const FormatException('invalid_clinic_day');
  }
  return (from: from, until: until);
}
