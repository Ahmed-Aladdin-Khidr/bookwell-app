import 'package:bookwell_sdk/bookwell_sdk.dart';
import 'package:dio/dio.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import '../../../core/analytics/native_usage_actions.dart';
import '../../../core/network/api_providers.dart';
import '../../availability/data/availability_providers.dart';
import '../../directory/data/directory_providers.dart';
import '../../profile/data/account_provider.dart';
part 'appointment_providers.g.dart';

typedef BookingPreview = ({PublicClinic clinic, PublicSlot slot});

@Riverpod(retry: directoryRetry)
Future<BookingPreview> bookingPreview(
  Ref ref,
  String slug,
  String slotId,
) async {
  if (!RegExp(
        r'^clinic-[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
      ).hasMatch(slug) ||
      !RegExp(
        r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
      ).hasMatch(slotId)) {
    throw const FormatException('invalid_booking_selection');
  }
  return loadNative(ref, UsageEventScreenEnum.booking, () async {
    final cancel = CancelToken();
    ref.onDispose(cancel.cancel);
    final directory = ref.watch(publicDirectoryApiProvider),
        availability = ref.watch(publicAvailabilityApiProvider);
    final responses = await Future.wait<dynamic>([
      directory.getPublicClinic(slug: slug, cancelToken: cancel),
      availability.getPublicSlot(
        slug: slug,
        slotId: slotId,
        cancelToken: cancel,
      ),
    ]);
    final clinic = (responses[0] as Response<PublicClinic>).data,
        slot = (responses[1] as Response<PublicSlot>).data;
    if (clinic == null || slot == null) {
      throw const FormatException('missing_booking_preview');
    }
    return (clinic: clinic, slot: slot);
  });
}

@Riverpod(retry: directoryRetry)
Future<PatientAppointmentPage> myAppointments(Ref ref, String uid) async {
  await ref.watch(accountProvider(uid).future);
  return loadNative(ref, UsageEventScreenEnum.appointment, () async {
    final cancel = CancelToken();
    ref.onDispose(cancel.cancel);
    final response = await ref
        .watch(clinicApiProvider(uid))
        .getAppointmentsApi()
        .listMyAppointments(limit: 20, cancelToken: cancel);
    if (response.data == null) {
      throw const FormatException('missing_appointments');
    }
    return response.data!;
  });
}
