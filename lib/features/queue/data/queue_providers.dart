import 'package:bookwell_sdk/bookwell_sdk.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import '../../../core/analytics/native_usage_actions.dart';
import '../../../core/analytics/native_usage_provider.dart';
import '../../../core/network/api_providers.dart';
import '../../../core/network/clinic_client.dart';
import '../../profile/data/account_provider.dart';
import '../../../core/polling/native_foreground_poller.dart';
part 'queue_providers.g.dart';

@riverpod
QueueApi publicQueueApi(Ref ref) {
  final client = createClinicClient(() async => null);
  ref.onDispose(() => client.dio.close(force: true));
  return client.getQueueApi();
}

void Function(UsageEventOutcomeEnum) _begin(Ref ref, bool refresh) =>
    ref
        .read(nativeUsageProvider)
        .asData
        ?.value
        .start(
          UsageEventScreenEnum.queue,
          refresh
              ? UsageEventActionEnum.refreshQueue
              : UsageEventActionEnum.viewQueue,
        ) ??
    (_) {};

@riverpod
NativeForegroundPoller<ClinicQueue> publicLiveQueue(Ref ref, String slug) {
  final api = ref.watch(publicQueueApiProvider);
  final poller = NativeForegroundPoller<ClinicQueue>(
    begin: (refresh) => _begin(ref, refresh),
    load: (cancel) => loadNative(ref, UsageEventScreenEnum.queue, () async {
      final result = (await api.getPublicClinicQueue(
        slug: slug,
        cancelToken: cancel,
      )).data;
      if (result == null) throw const FormatException('missing_queue');
      return result;
    }),
  );
  ref.onDispose(poller.dispose);
  poller.start();
  return poller;
}

@riverpod
NativeForegroundPoller<MyAppointmentQueue> patientLiveQueue(
  Ref ref,
  String uid,
  String appointmentId,
) {
  final api = ref.watch(clinicApiProvider(uid)).getQueueApi(),
      account = ref.watch(accountProvider(uid).future);
  final poller = NativeForegroundPoller<MyAppointmentQueue>(
    begin: (refresh) => _begin(ref, refresh),
    terminal: (data) => [
      MyAppointmentQueueStatusEnum.completed,
      MyAppointmentQueueStatusEnum.cancelled,
      MyAppointmentQueueStatusEnum.noShow,
    ].contains(data.status),
    load: (cancel) => loadNative(ref, UsageEventScreenEnum.queue, () async {
      await account;
      if (cancel.isCancelled) throw cancel.cancelError!;
      final result = (await api.getMyAppointmentQueue(
        appointmentId: appointmentId,
        cancelToken: cancel,
      )).data;
      if (result == null) throw const FormatException('missing_queue');
      return result;
    }),
  );
  ref.onDispose(poller.dispose);
  poller.start();
  return poller;
}

class StaffQueueWindow {
  const StaffQueueWindow({
    required this.queue,
    required this.arrivalRequests,
    required this.appointments,
    required this.nextAfter,
  });
  final ClinicQueue queue;
  final int arrivalRequests;
  final List<StaffAppointment> appointments;
  final String? nextAfter;
}

@riverpod
NativeForegroundPoller<StaffQueueWindow> staffLiveQueue(
  Ref ref,
  String uid,
  int clinicId,
  String permissionScope,
  int pages,
) {
  final api = ref.watch(clinicApiProvider(uid)).getQueueApi(),
      account = ref.watch(accountProvider(uid).future);
  final poller = NativeForegroundPoller<StaffQueueWindow>(
    begin: (refresh) => _begin(ref, refresh),
    load: (cancel) => loadNative(ref, UsageEventScreenEnum.queue, () async {
      await account;
      if (cancel.isCancelled) throw cancel.cancelError!;
      StaffClinicQueue? result;
      String? after;
      final rows = <String, StaffAppointment>{};
      if (pages < 1) throw const FormatException('invalid_page_count');
      for (var page = 0; page < pages; page++) {
        if (cancel.isCancelled) throw cancel.cancelError!;
        result = (await api.getStaffClinicQueue(
          clinicId: clinicId,
          limit: 20,
          after: after,
          cancelToken: cancel,
        )).data;
        if (result == null) throw const FormatException('missing_staff_queue');
        for (final row in result.appointments) {
          rows[row.appointment.id] = row;
        }
        if (result.nextAfter == null) break;
        if (result.nextAfter == after) {
          throw const FormatException('invalid_queue_cursor');
        }
        after = result.nextAfter;
      }
      return StaffQueueWindow(
        queue: result!.queue,
        arrivalRequests: result.arrivalRequests,
        appointments: List.unmodifiable(rows.values),
        nextAfter: result.nextAfter,
      );
    }),
  );
  ref.onDispose(poller.dispose);
  poller.start();
  return poller;
}
