import 'package:bookwell_sdk/bookwell_sdk.dart';
import 'package:dio/dio.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import '../../../core/analytics/native_usage_actions.dart';
import '../../../core/network/api_providers.dart';
import '../../../core/network/clinic_client.dart';
import '../../directory/data/directory_providers.dart';
part 'availability_providers.g.dart';

@riverpod
AvailabilityApi publicAvailabilityApi(Ref ref) {
  final client = createClinicClient(() async => null);
  ref.onDispose(() => client.dio.close(force: true));
  return client.getAvailabilityApi();
}

@Riverpod(retry: directoryRetry)
Future<PublicSlotPage> publicSlots(Ref ref, String slug) async {
  if (!RegExp(
    r'^clinic-[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
  ).hasMatch(slug)) {
    throw const FormatException('invalid_clinic');
  }
  return loadNative(ref, UsageEventScreenEnum.clinicAvailability, () async {
    final cancel = CancelToken();
    ref.onDispose(cancel.cancel);
    final result = await ref
        .watch(publicAvailabilityApiProvider)
        .listPublicSlots(slug: slug, limit: 20, cancelToken: cancel);
    if (result.data == null) {
      throw const FormatException('missing_availability');
    }
    return result.data!;
  });
}

@Riverpod(retry: directoryRetry)
Future<ManagedSlotPage> managedSlots(Ref ref, String uid, int clinicId) async {
  return loadNative(ref, UsageEventScreenEnum.clinicAvailability, () async {
    final cancel = CancelToken();
    ref.onDispose(cancel.cancel);
    final result = await ref
        .watch(clinicApiProvider(uid))
        .getAvailabilityApi()
        .listManagedSlots(clinicId: clinicId, limit: 20, cancelToken: cancel);
    if (result.data == null) {
      throw const FormatException('missing_availability');
    }
    return result.data!;
  });
}

@Riverpod(retry: directoryRetry)
Future<StaffPage> availabilityPractitioners(
  Ref ref,
  String uid,
  int clinicId,
) async {
  return loadNative(ref, UsageEventScreenEnum.clinicAvailability, () async {
    final cancel = CancelToken();
    ref.onDispose(cancel.cancel);
    final result = await ref
        .watch(clinicApiProvider(uid))
        .getStaffApi()
        .getStaff(clinicId: clinicId, limit: 25, cancelToken: cancel);
    if (result.data == null) {
      throw const FormatException('missing_practitioners');
    }
    return result.data!;
  });
}
