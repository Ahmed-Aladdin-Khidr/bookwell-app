import 'package:bookwell_sdk/bookwell_sdk.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_providers.dart';
import '../../reception/data/clinic_day.dart';
import '../domain/office_models.dart';

final officeGatewayProvider =
    Provider.family<OfficeGateway, ({String uid, int clinicId})>(
      (ref, args) => HostedOfficeGateway(
        ref.watch(clinicApiProvider(args.uid)),
        args.clinicId,
      ),
    );

abstract class OfficeGateway {
  Future<OfficeDeskData> load(
    ClinicDayWindow range,
    CancelToken cancel, {
    int appointmentPages = 1,
    int slotPages = 1,
    int queuePages = 1,
  });
  Future<DeskLookup> lookup(String phone, CancelToken cancel);
  Future<void> create(OfficeDraft draft, CancelToken cancel);
  Future<void> act(
    DeskRecord row,
    DeskAction action,
    String requestId,
    CancelToken cancel, {
    String? phone,
    String? patientName,
  });
  Future<void> policy(
    String policy,
    int revision,
    String requestId,
    CancelToken cancel,
  );
  Future<void> next(
    DeskRecord row,
    int revision,
    String requestId,
    CancelToken cancel,
  );
}

class HostedOfficeGateway implements OfficeGateway {
  HostedOfficeGateway(this.client, this.clinicId);
  final BookwellSdk client;
  final int clinicId;
  @override
  Future<OfficeDeskData> load(
    ClinicDayWindow range,
    CancelToken cancel, {
    int appointmentPages = 1,
    int slotPages = 1,
    int queuePages = 1,
  }) async {
    final response = await (
      client.getReceptionApi().getClinicAppointments(
        clinicId: clinicId,
        from: range.from,
        until: range.until,
        limit: 50,
        cancelToken: cancel,
      ),
      client.getOfficeAppointmentsApi().listOfficeAppointments(
        clinicId: clinicId,
        from: range.from,
        until: range.until,
        limit: 50,
        cancelToken: cancel,
      ),
      client.getAvailabilityApi().listManagedSlots(
        clinicId: clinicId,
        from: range.from,
        limit: 50,
        cancelToken: cancel,
      ),
      client.getQueueApi().getStaffClinicQueue(
        clinicId: clinicId,
        limit: 50,
        cancelToken: cancel,
      ),
    ).wait;
    final patients = response.$1.data,
        manual = response.$2.data,
        available = response.$3.data,
        queue = response.$4.data;
    if (patients == null ||
        manual == null ||
        available == null ||
        queue == null ||
        queue.queuePolicy == null ||
        queue.queueRevision == null) {
      throw const FormatException('desk_not_ready');
    }
    final records = [
          ...patients.appointments
              .where(
                (r) => r.appointment.kind == PatientAppointmentKindEnum.clinic,
              )
              .map(DeskRecord.patient),
          ...manual.appointments.map(DeskRecord.office),
        ],
        slots = [...available.slots],
        present = [
          ...queue.appointments
              .where(
                (r) => r.appointment.kind == PatientAppointmentKindEnum.clinic,
              )
              .map(DeskRecord.patient),
          ...(queue.officeAppointments ?? <OfficeAppointment>[]).map(
            DeskRecord.office,
          ),
        ];
    var patientAfter = patients.nextAfter,
        officeAfter = manual.nextAfter,
        slotAfter = available.nextAfter,
        queueAfter = queue.nextAfter;
    for (
      var page = 1;
      page < appointmentPages && (patientAfter != null || officeAfter != null);
      page++
    ) {
      if (patientAfter != null) {
        final next = (await client.getReceptionApi().getClinicAppointments(
          clinicId: clinicId,
          from: range.from,
          until: range.until,
          after: patientAfter,
          limit: 50,
          cancelToken: cancel,
        )).data;
        if (next == null) throw const FormatException('missing_page');
        records.addAll(
          next.appointments
              .where(
                (r) => r.appointment.kind == PatientAppointmentKindEnum.clinic,
              )
              .map(DeskRecord.patient),
        );
        patientAfter = next.nextAfter;
      }
      if (officeAfter != null) {
        final next =
            (await client.getOfficeAppointmentsApi().listOfficeAppointments(
              clinicId: clinicId,
              from: range.from,
              until: range.until,
              after: officeAfter,
              limit: 50,
              cancelToken: cancel,
            )).data;
        if (next == null) throw const FormatException('missing_page');
        records.addAll(next.appointments.map(DeskRecord.office));
        officeAfter = next.nextAfter;
      }
    }
    for (var page = 1; page < slotPages && slotAfter != null; page++) {
      final next = (await client.getAvailabilityApi().listManagedSlots(
        clinicId: clinicId,
        from: range.from,
        after: slotAfter,
        limit: 50,
        cancelToken: cancel,
      )).data;
      if (next == null) throw const FormatException('missing_page');
      slots.addAll(next.slots);
      slotAfter = next.nextAfter;
    }
    for (var page = 1; page < queuePages && queueAfter != null; page++) {
      final next = (await client.getQueueApi().getStaffClinicQueue(
        clinicId: clinicId,
        after: queueAfter,
        limit: 50,
        cancelToken: cancel,
      )).data;
      if (next == null || next.queueRevision != queue.queueRevision) {
        throw const FormatException('queue_changed');
      }
      present.addAll([
        ...next.appointments
            .where(
              (r) => r.appointment.kind == PatientAppointmentKindEnum.clinic,
            )
            .map(DeskRecord.patient),
        ...(next.officeAppointments ?? <OfficeAppointment>[]).map(
          DeskRecord.office,
        ),
      ]);
      queueAfter = next.nextAfter;
    }
    return OfficeDeskData(
      records: records,
      slots: slots,
      present: present,
      queue: queue.queue,
      policy: queue.queuePolicy!.value,
      revision: queue.queueRevision!,
      moreAppointments: patientAfter != null || officeAfter != null,
      moreSlots: slotAfter != null,
      moreQueue: queueAfter != null,
    );
  }

  @override
  Future<DeskLookup> lookup(String phone, CancelToken cancel) async {
    final result = (await client.getReceptionApi().lookupClinicBookingsByPhone(
      clinicId: clinicId,
      bookingPhoneLookup: BookingPhoneLookup(phone: phone),
      cancelToken: cancel,
    )).data;
    if (result == null) throw const FormatException('missing_lookup');
    return DeskLookup([
      ...result.appointments
          .where((r) => r.appointment.kind == PatientAppointmentKindEnum.clinic)
          .map(DeskRecord.patient),
      ...result.officeAppointments.map(DeskRecord.office),
    ], truncated: result.truncated);
  }

  @override
  Future<void> create(OfficeDraft draft, CancelToken cancel) async {
    final result =
        (await client.getOfficeAppointmentsApi().createOfficeAppointment(
          clinicId: clinicId,
          officeAppointmentCreate: draft.toCommand(),
          cancelToken: cancel,
        )).data;
    if (result == null ||
        result.slotId != draft.slotId ||
        result.contact.name != draft.contact.name ||
        result.contact.phone != draft.contact.phone) {
      throw const FormatException('invalid_office_result');
    }
  }

  @override
  Future<void> act(
    DeskRecord row,
    DeskAction action,
    String requestId,
    CancelToken cancel, {
    String? phone,
    String? patientName,
  }) async {
    final args = row.source == DeskSource.patient;
    DeskRecord result;
    if (action == DeskAction.confirm) {
      final body = BookingConfirmation(
        confirmBooking: true,
        requestId: requestId,
      );
      if (args) {
        final r =
            (await client.getReceptionApi().confirmClinicAppointmentBooking(
              clinicId: clinicId,
              appointmentId: row.id,
              bookingConfirmation: body,
              cancelToken: cancel,
            )).data;
        if (r == null) throw const FormatException('missing_record');
        result = DeskRecord.patient(r);
      } else {
        final r =
            (await client
                    .getOfficeAppointmentsApi()
                    .confirmOfficeAppointmentBooking(
                      clinicId: clinicId,
                      appointmentId: row.id,
                      bookingConfirmation: body,
                      cancelToken: cancel,
                    ))
                .data;
        if (r == null) throw const FormatException('missing_record');
        result = DeskRecord.office(r);
      }
    } else if (action == DeskAction.reject) {
      final body = ClinicBookingRejection(
        confirmPhoneFollowUp: true,
        requestId: requestId,
      );
      if (args) {
        final r =
            (await client.getReceptionApi().rejectClinicAppointmentBooking(
              clinicId: clinicId,
              appointmentId: row.id,
              clinicBookingRejection: body,
              cancelToken: cancel,
            )).data;
        if (r == null) throw const FormatException('missing_record');
        result = DeskRecord.patient(r);
      } else {
        final r =
            (await client
                    .getOfficeAppointmentsApi()
                    .rejectOfficeAppointmentBooking(
                      clinicId: clinicId,
                      appointmentId: row.id,
                      clinicBookingRejection: body,
                      cancelToken: cancel,
                    ))
                .data;
        if (r == null) throw const FormatException('missing_record');
        result = DeskRecord.office(r);
      }
    } else if (action == DeskAction.arrive) {
      if (phone == null) throw const FormatException('phone_required');
      final body = CheckInConfirmation(
        confirmPresent: true,
        patientPhone: phone,
        patientName: patientName,
      );
      if (args) {
        final r = (await client.getReceptionApi().confirmAppointmentCheckIn(
          clinicId: clinicId,
          appointmentId: row.id,
          checkInConfirmation: body,
          cancelToken: cancel,
        )).data;
        if (r == null) throw const FormatException('missing_record');
        result = DeskRecord.patient(r);
      } else {
        final r =
            (await client
                    .getOfficeAppointmentsApi()
                    .confirmOfficeAppointmentArrival(
                      clinicId: clinicId,
                      appointmentId: row.id,
                      checkInConfirmation: body,
                      cancelToken: cancel,
                    ))
                .data;
        if (r == null) throw const FormatException('missing_record');
        result = DeskRecord.office(r);
      }
    } else if (action == DeskAction.start) {
      final body = ConsultationStart(confirmStart: true);
      if (args) {
        final r = (await client.getConsultationsApi().startClinicConsultation(
          clinicId: clinicId,
          appointmentId: row.id,
          consultationStart: body,
          cancelToken: cancel,
        )).data;
        if (r == null) throw const FormatException('missing_record');
        result = DeskRecord.patient(r);
      } else {
        final r =
            (await client.getOfficeAppointmentsApi().startOfficeConsultation(
              clinicId: clinicId,
              appointmentId: row.id,
              consultationStart: body,
              cancelToken: cancel,
            )).data;
        if (r == null) throw const FormatException('missing_record');
        result = DeskRecord.office(r);
      }
    } else {
      final body = ConsultationComplete(confirmComplete: true);
      if (args) {
        final r =
            (await client.getConsultationsApi().completeClinicConsultation(
              clinicId: clinicId,
              appointmentId: row.id,
              consultationComplete: body,
              cancelToken: cancel,
            )).data;
        if (r == null) throw const FormatException('missing_record');
        result = DeskRecord.patient(r);
      } else {
        final r =
            (await client.getOfficeAppointmentsApi().completeOfficeConsultation(
              clinicId: clinicId,
              appointmentId: row.id,
              consultationComplete: body,
              cancelToken: cancel,
            )).data;
        if (r == null) throw const FormatException('missing_record');
        result = DeskRecord.office(r);
      }
    }
    final accepted = switch (action) {
      DeskAction.confirm =>
        result.confirmed != null &&
            !['cancelled', 'no_show'].contains(result.status),
      DeskAction.arrive =>
        result.arrived != null &&
            [
              'checked_in',
              'in_consultation',
              'completed',
            ].contains(result.status),
      DeskAction.reject => result.status == 'cancelled',
      DeskAction.start => result.status == 'in_consultation',
      DeskAction.complete => result.status == 'completed',
    };
    if (!accepted) throw const FormatException('appointment_changed');
  }

  @override
  Future<void> policy(
    String policy,
    int revision,
    String requestId,
    CancelToken cancel,
  ) async {
    final result = (await client.getReceptionApi().updateClinicQueueSettings(
      clinicId: clinicId,
      clinicQueueUpdate: ClinicQueueUpdate.fromJson({
        'policy': policy,
        'expectedRevision': revision,
        'requestId': requestId,
      }),
      cancelToken: cancel,
    )).data;
    if (result == null) throw const FormatException('missing_settings');
  }

  @override
  Future<void> next(
    DeskRecord row,
    int revision,
    String requestId,
    CancelToken cancel,
  ) async {
    final result = (await client.getReceptionApi().moveClinicQueueNext(
      clinicId: clinicId,
      clinicQueueMoveNext: ClinicQueueMoveNext.fromJson({
        'source': row.source.name,
        'appointmentId': row.id,
        'expectedRevision': revision,
        'requestId': requestId,
      }),
      cancelToken: cancel,
    )).data;
    if (result == null) throw const FormatException('missing_queue');
  }
}
