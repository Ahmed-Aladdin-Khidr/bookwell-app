import 'package:bookwell_sdk/bookwell_sdk.dart';

enum AppointmentAction { book, arrive, checkIn, cancel }

/// HTTP success may replay a record that no longer matches the requested action.
UsageEventOutcomeEnum appointmentActionOutcome(
  AppointmentAction action,
  PatientAppointment appointment,
) {
  final checkedIn =
      appointment.kind == PatientAppointmentKindEnum.clinic &&
      appointment.status == PatientAppointmentStatusEnum.checkedIn &&
      appointment.checkedInAt != null;
  final accepted = switch (action) {
    AppointmentAction.book => {
      PatientAppointmentStatusEnum.scheduled,
      PatientAppointmentStatusEnum.checkedIn,
      PatientAppointmentStatusEnum.inConsultation,
    }.contains(appointment.status),
    AppointmentAction.cancel =>
      appointment.status == PatientAppointmentStatusEnum.cancelled,
    AppointmentAction.checkIn => checkedIn,
    AppointmentAction.arrive =>
      checkedIn ||
          (appointment.kind == PatientAppointmentKindEnum.clinic &&
              appointment.status == PatientAppointmentStatusEnum.scheduled &&
              appointment.arrivalRequestedAt != null),
  };
  return accepted
      ? UsageEventOutcomeEnum.success
      : UsageEventOutcomeEnum.conflict;
}
