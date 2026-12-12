import 'package:bookwell_sdk/bookwell_sdk.dart';
import 'package:dio/dio.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import '../../../core/analytics/native_usage_actions.dart';
import '../../../core/network/api_providers.dart';
import '../../directory/data/directory_providers.dart';
import '../../profile/data/account_provider.dart';
import 'clinic_day.dart';
part 'reception_providers.g.dart';

// permissionScope partitions private cached responses after a role change; it is never sent as server authority.
@Riverpod(retry: directoryRetry)
Future<StaffAppointmentPage> clinicAppointments(
  Ref ref,
  String uid,
  int clinicId,
  String day,
  String zone,
  String permissionScope,
) async {
  final range = clinicDayWindow(day, zone),
      client = ref.watch(clinicApiProvider(uid)),
      account = ref.watch(accountProvider(uid).future),
      cancel = CancelToken();
  var disposed = false;
  ref.onDispose(() {
    disposed = true;
    cancel.cancel();
  });
  await account;
  if (disposed) throw const FormatException('request_cancelled');
  return loadNative(ref, UsageEventScreenEnum.clinic, () async {
    final data = (await client.getReceptionApi().getClinicAppointments(
      clinicId: clinicId,
      from: range.from,
      until: range.until,
      limit: 20,
      cancelToken: cancel,
    )).data;
    if (data == null) {
      throw const FormatException('missing_clinic_appointments');
    }
    return data;
  });
}
