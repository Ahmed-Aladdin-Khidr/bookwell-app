import 'package:bookwell_sdk/bookwell_sdk.dart';
import '../../patient_contact/domain/patient_contact.dart';

enum DeskSource { patient, office }

enum DeskAction { confirm, arrive, reject, start, complete }

/// Clinic-private view state. Never serialize into AI requests or telemetry.
class DeskRecord {
  const DeskRecord({
    required this.source,
    required this.id,
    required this.slotId,
    required this.name,
    required this.phone,
    required this.startsAt,
    required this.endsAt,
    required this.status,
    required this.clinician,
    this.clinicianAr = '',
    this.confirmed,
    this.arrived,
    this.clinical = false,
    this.rank = 0,
  });
  final DeskSource source;
  final String id, slotId, name, phone, status, clinician, clinicianAr;
  final int startsAt, endsAt, rank;
  final int? confirmed, arrived;
  final bool clinical;
  factory DeskRecord.patient(StaffAppointment row) => DeskRecord(
    source: DeskSource.patient,
    id: row.appointment.id,
    slotId: row.appointment.slotId,
    name: row.patient.name,
    phone: row.patient.phone,
    startsAt: row.appointment.startsAt,
    endsAt: row.appointment.endsAt,
    status: row.appointment.status.value,
    clinician: row.appointment.practitioner.publicName,
    clinicianAr: row.appointment.practitioner.publicNameAr,
    confirmed: row.appointment.bookingConfirmedAt,
    arrived: row.appointment.checkedInAt,
    clinical: row.canManageConsultation == true,
    rank: row.queueRank ?? row.appointment.checkedInAt ?? 0,
  );
  factory DeskRecord.office(OfficeAppointment row) => DeskRecord(
    source: DeskSource.office,
    id: row.id,
    slotId: row.slotId,
    name: row.contact.name,
    phone: row.contact.phone,
    startsAt: row.startsAt,
    endsAt: row.endsAt,
    status: row.status.value,
    clinician: row.practitioner.publicName,
    clinicianAr: row.practitioner.publicNameAr,
    confirmed: row.bookingConfirmedAt,
    arrived: row.checkedInAt,
    clinical: row.canManageConsultation,
    rank: row.queueRank ?? row.checkedInAt ?? 0,
  );
}

class OfficeDraft {
  const OfficeDraft({
    required this.slotId,
    required this.contact,
    required this.confirmBooking,
    required this.present,
    required this.requestId,
    this.previous,
  });
  final String slotId, requestId;
  final PatientContactDraft contact;
  final bool confirmBooking, present;
  final DeskRecord? previous;
  OfficeAppointmentCreate toCommand() => OfficeAppointmentCreate.fromJson({
    'slotId': slotId,
    'contact': {'name': contact.name, 'phone': contact.phone},
    'confirmBooking': confirmBooking,
    'confirmPresent': present,
    'requestId': requestId,
    if (previous != null)
      'replacement': {
        'source': previous!.source.name,
        'appointmentId': previous!.id,
        'confirmReplacement': true,
        'confirmPhoneFollowUp': true,
      },
  });
}

class OfficeDeskData {
  const OfficeDeskData({
    required this.records,
    required this.slots,
    required this.present,
    required this.queue,
    required this.policy,
    required this.revision,
    this.moreAppointments = false,
    this.moreSlots = false,
    this.moreQueue = false,
  });
  final List<DeskRecord> records, present;
  final List<ManagedSlot> slots;
  final ClinicQueue queue;
  final String policy;
  final int revision;
  final bool moreAppointments, moreSlots, moreQueue;
}

class DeskLookup {
  const DeskLookup(this.records, {this.truncated = false});
  final List<DeskRecord> records;
  final bool truncated;
}
