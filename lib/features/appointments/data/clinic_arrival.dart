import 'package:bookwell_sdk/bookwell_sdk.dart';
import '../../availability/data/clinic_time.dart';

/// Advisory UI eligibility. The server rechecks identity, assignment and clinic day.
bool canRequestClinicArrival(PatientAppointment appointment, {DateTime? now}) {
  if (appointment.kind != PatientAppointmentKindEnum.clinic ||
      appointment.status != PatientAppointmentStatusEnum.scheduled ||
      !appointment.practitionerAvailable ||
      appointment.arrivalRequestedAt != null ||
      appointment.checkedInAt != null) {
    return false;
  }
  try {
    final current = clinicInstant(
      (now ?? DateTime.now()).millisecondsSinceEpoch,
      appointment.clinic.timezone,
    );
    final booked = clinicInstant(
      appointment.startsAt,
      appointment.clinic.timezone,
    );
    return current.year == booked.year &&
        current.month == booked.month &&
        current.day == booked.day;
  } catch (_) {
    return false;
  }
}
