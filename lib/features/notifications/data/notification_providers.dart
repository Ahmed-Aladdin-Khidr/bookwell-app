import 'package:bookwell_sdk/bookwell_sdk.dart';
import 'package:dio/dio.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import '../../../core/analytics/native_usage_actions.dart';
import '../../../core/analytics/native_usage_provider.dart';
import '../../../core/network/api_providers.dart';
import '../../../core/polling/native_foreground_poller.dart';
import '../../profile/data/account_provider.dart';
part 'notification_providers.g.dart';

class NativeInboxWindow {
  const NativeInboxWindow({
    required this.notifications,
    required this.unreadCount,
    required this.generatedAt,
    required this.nextAfter,
  });
  final List<InboxNotification> notifications;
  final int unreadCount, generatedAt;
  final String? nextAfter;
}

class NativeNotificationSummary {
  const NativeNotificationSummary(this.unreadCount, this.generatedAt);
  final int unreadCount, generatedAt;
}

void Function(UsageEventOutcomeEnum) _begin(
  Ref ref,
  UsageEventActionEnum action,
) =>
    ref
        .read(nativeUsageProvider)
        .asData
        ?.value
        .start(UsageEventScreenEnum.notifications, action) ??
    (_) {};
void _start<T>(Ref ref, NativeForegroundPoller<T> poller) {
  var disposed = false;
  ref.onDispose(() {
    disposed = true;
    poller.dispose();
  });
  ref
      .read(nativeUsageProvider.future)
      .then(
        (_) {
          if (!disposed) poller.start();
        },
        onError: (_) {
          if (!disposed) poller.start();
        },
      );
}

@riverpod
NativeForegroundPoller<NativeNotificationSummary> notificationSummary(
  Ref ref,
  String uid,
) {
  final api = ref.watch(clinicApiProvider(uid)).getNotificationsApi(),
      account = ref.watch(accountProvider(uid).future);
  final poller = NativeForegroundPoller<NativeNotificationSummary>(
    interval: const Duration(seconds: 30),
    begin: (_) => _begin(ref, UsageEventActionEnum.refreshNotifications),
    load: (cancel) => loadNative(
      ref,
      UsageEventScreenEnum.notifications,
      () async {
        await account;
        if (cancel.isCancelled) throw cancel.cancelError!;
        final page = (await api.getMyNotifications(
          limit: 1,
          unreadOnly: true,
          cancelToken: cancel,
        )).data;
        if (page == null) throw const FormatException('missing_notifications');
        return NativeNotificationSummary(page.unreadCount, page.generatedAt);
      },
    ),
  );
  _start(ref, poller);
  return poller;
}

@riverpod
NativeForegroundPoller<NativeInboxWindow> notificationInbox(
  Ref ref,
  String uid,
  int pages,
  bool unreadOnly,
) {
  final api = ref.watch(clinicApiProvider(uid)).getNotificationsApi(),
      account = ref.watch(accountProvider(uid).future);
  final poller = NativeForegroundPoller<NativeInboxWindow>(
    interval: const Duration(seconds: 30),
    begin: (refresh) => _begin(
      ref,
      refresh
          ? UsageEventActionEnum.refreshNotifications
          : UsageEventActionEnum.viewNotifications,
    ),
    load: (cancel) =>
        loadNative(ref, UsageEventScreenEnum.notifications, () async {
          await account;
          if (cancel.isCancelled) throw cancel.cancelError!;
          if (pages < 1) throw const FormatException('invalid_page_count');
          final items = <int, InboxNotification>{};
          NotificationPage? page;
          String? after;
          for (var index = 0; index < pages; index++) {
            if (cancel.isCancelled) throw cancel.cancelError!;
            page = (await api.getMyNotifications(
              limit: 20,
              unreadOnly: unreadOnly,
              after: after,
              cancelToken: cancel,
            )).data;
            if (page == null) {
              throw const FormatException('missing_notifications');
            }
            for (final item in page.notifications) {
              items[item.id] = item;
            }
            if (page.nextAfter == null) break;
            if (page.nextAfter == after) {
              throw const FormatException('invalid_notification_cursor');
            }
            after = page.nextAfter;
          }
          return NativeInboxWindow(
            notifications: List.unmodifiable(items.values),
            unreadCount: page!.unreadCount,
            generatedAt: page.generatedAt,
            nextAfter: page.nextAfter,
          );
        }),
  );
  _start(ref, poller);
  return poller;
}

class NativeNotificationContext {
  const NativeNotificationContext({
    required this.appointment,
    required this.loadedAt,
    this.staff,
    this.clinic,
  });
  final PatientAppointment appointment;
  final int loadedAt;
  final StaffAppointment? staff;
  final ClinicMembership? clinic;
}

@riverpod
NativeForegroundPoller<NativeNotificationContext> notificationContext(
  Ref ref,
  String uid,
  int clinicId,
  String appointmentId,
) {
  final client = ref.watch(clinicApiProvider(uid)),
      account = ref.watch(accountProvider(uid).future);
  final poller = NativeForegroundPoller<NativeNotificationContext>(
    interval: const Duration(seconds: 30),
    begin: (refresh) => _begin(
      ref,
      refresh
          ? UsageEventActionEnum.refreshNotifications
          : UsageEventActionEnum.openNotification,
    ),
    load: (cancel) =>
        loadNative(ref, UsageEventScreenEnum.notifications, () async {
          await account;
          if (cancel.isCancelled) throw cancel.cancelError!;
          try {
            final appointment =
                (await client.getAppointmentsApi().getMyAppointment(
                  appointmentId: appointmentId,
                  cancelToken: cancel,
                )).data;
            if (appointment == null ||
                appointment.id != appointmentId ||
                appointment.clinic.clinicId != clinicId) {
              throw const FormatException('invalid_appointment_context');
            }
            return NativeNotificationContext(
              appointment: appointment,
              loadedAt: DateTime.now().millisecondsSinceEpoch,
            );
          } on DioException catch (error) {
            if (error.response?.statusCode != 404) rethrow;
          }
          if (cancel.isCancelled) throw cancel.cancelError!;
          final record = (await client.getReceptionApi().getClinicAppointment(
            clinicId: clinicId,
            appointmentId: appointmentId,
            cancelToken: cancel,
          )).data;
          if (record == null ||
              record.appointment.id != appointmentId ||
              record.appointment.clinic.clinicId != clinicId) {
            throw const FormatException('invalid_appointment_context');
          }
          final current = (await client.getAccountApi().getAccount(
            cancelToken: cancel,
          )).data;
          final memberships = current?.clinics.where(
            (item) =>
                item.clinicId == clinicId &&
                (item.isOwner || item.role != ClinicMembershipRoleEnum.patient),
          );
          if (memberships == null || memberships.isEmpty) {
            final options = RequestOptions();
            throw DioException(
              requestOptions: options,
              response: Response(requestOptions: options, statusCode: 403),
            );
          }
          return NativeNotificationContext(
            appointment: record.appointment,
            staff: record,
            clinic: memberships.first,
            loadedAt: DateTime.now().millisecondsSinceEpoch,
          );
        }),
  );
  _start(ref, poller);
  return poller;
}
