import '../../push/presentation/native_push_preferences.dart';
import 'package:bookwell_sdk/bookwell_sdk.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/analytics/native_usage_actions.dart';
import '../../../core/i18n/app_language.dart';
import '../../../core/network/api_providers.dart';
import '../../../core/polling/native_foreground_poller.dart';
import '../../auth/data/auth_providers.dart';
import '../../profile/data/account_provider.dart';
import '../data/notification_providers.dart';
import 'notification_scaffold.dart';
import 'notification_copy.dart';
import 'native_notification_context_screen.dart';

class NativeNotificationsScreen extends ConsumerWidget {
  const NativeNotificationsScreen({required this.uid, super.key});
  final String uid;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ar = ref.watch(appLanguageProvider) == 'ar',
        identity = ref.watch(authIdentityProvider).asData?.value;
    if (identity?.uid != uid || identity?.verified != true) {
      return NotificationScaffold(
        ar: ar,
        child: Text(
          ar
              ? 'سجّل الدخول مجددًا لعرض تحديثاتك.'
              : 'Sign in again to see your updates.',
        ),
      );
    }
    final account = ref.watch(accountProvider(uid));
    if (account.asData == null) {
      return NotificationScaffold(
        ar: ar,
        child: account.isLoading
            ? const Center(child: CircularProgressIndicator())
            : Column(
                children: [
                  Text(
                    ar
                        ? 'تعذر تحميل تحديثاتك. حاول مجددًا.'
                        : 'Your updates could not be loaded. Please try again.',
                  ),
                  OutlinedButton(
                    onPressed: () => ref.invalidate(accountProvider(uid)),
                    child: Text(ar ? 'حاول مجددًا' : 'Try again'),
                  ),
                ],
              ),
      );
    }
    final scope = account.asData!.value.clinics
        .map((item) => '${item.clinicId}:${item.role.name}:${item.isOwner}')
        .join('|');
    return _InboxSession(key: ValueKey('$uid:$scope'), uid: uid);
  }
}

class _InboxSession extends ConsumerStatefulWidget {
  const _InboxSession({required this.uid, super.key});
  final String uid;
  @override
  ConsumerState<_InboxSession> createState() => _InboxSessionState();
}

class _InboxSessionState extends ConsumerState<_InboxSession> {
  int _pages = 1;
  bool _unreadOnly = false;
  int? _busy;
  String? _notice;
  CancelToken? _request;
  @override
  void dispose() {
    _request?.cancel();
    super.dispose();
  }

  String t(String en, String ar) =>
      ref.read(appLanguageProvider) == 'ar' ? ar : en;
  Future<void> read(
    InboxNotification item,
    NativeForegroundPoller<NativeInboxWindow> poller,
  ) async {
    if (_busy != null ||
        item.readAt != null ||
        poller.value.busy ||
        poller.value.failure != null) {
      return;
    }
    setState(() {
      _busy = item.id;
      _notice = null;
    });
    final cancel = CancelToken();
    _request = cancel;
    final finish = startNativeAction(
      ref,
      UsageEventScreenEnum.notifications,
      UsageEventActionEnum.readNotification,
    );
    try {
      final updated =
          (await ref
                  .read(clinicApiProvider(widget.uid))
                  .getNotificationsApi()
                  .markMyNotificationRead(
                    notificationId: item.id,
                    notificationRead: NotificationRead(confirmRead: true),
                    cancelToken: cancel,
                  ))
              .data;
      if (updated == null || updated.id != item.id || updated.readAt == null) {
        throw const FormatException('invalid_notification_acknowledgement');
      }
      finish(
        cancel.isCancelled
            ? UsageEventOutcomeEnum.cancelled
            : UsageEventOutcomeEnum.success,
      );
      if (mounted && !cancel.isCancelled) {
        setState(() => _notice = 'saved');
        poller.refreshAfterChange();
        ref.read(notificationSummaryProvider(widget.uid)).refreshAfterChange();
      }
    } catch (error) {
      finish(
        cancel.isCancelled
            ? UsageEventOutcomeEnum.cancelled
            : nativeOutcome(error),
      );
      if (mounted && !cancel.isCancelled) {
        final code = error is DioException ? error.response?.statusCode : null;
        if (code == 401 || code == 403) {
          poller.blockAccess();
          ref.read(notificationSummaryProvider(widget.uid)).blockAccess();
          setState(() => _notice = null);
        } else {
          setState(
            () => _notice = code == 404 || code == 409 ? 'changed' : 'failed',
          );
          poller.refreshAfterChange();
        }
      }
    } finally {
      if (mounted && !cancel.isCancelled) setState(() => _busy = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ar = ref.watch(appLanguageProvider) == 'ar',
        poller = ref.watch(
          notificationInboxProvider(widget.uid, _pages, _unreadOnly),
        );
    return NotificationScaffold(
      ar: ar,
      child: ValueListenableBuilder(
        valueListenable: poller,
        builder: (context, state, _) {
          final data = state.data;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                t('Notifications', 'الإشعارات'),
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 12),
              Text(
                t(
                  'Appointment updates for you and the clinics you work with.',
                  'تحديثات مواعيدك والعيادات التي تعمل معها.',
                ),
              ),
              const SizedBox(height: 8),
              Text(
                t(
                  'Only you can see your inbox. Clinic updates depend on your current access.',
                  'صندوق الإشعارات خاص بك. تعتمد تحديثات العيادة على صلاحياتك الحالية.',
                ),
              ),
              const SizedBox(height: 8),
              Text(
                t(
                  'Update times use your device’s local time.',
                  'تُعرض أوقات التحديثات حسب التوقيت المحلي لجهازك.',
                ),
              ),
              const SizedBox(height: 16),
              NativePushPreferences(uid: widget.uid),
              if (data != null)
                Semantics(
                  liveRegion: true,
                  child: Text(
                    '${t('Unread', 'غير المقروءة')}: ${data.unreadCount}',
                  ),
                ),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  ChoiceChip(
                    label: Text(t('All updates', 'كل التحديثات')),
                    selected: !_unreadOnly,
                    onSelected:
                        _busy != null || state.failure == PollingFailure.denied
                        ? null
                        : (_) => setState(() {
                            _unreadOnly = false;
                            _pages = 1;
                            _notice = null;
                          }),
                  ),
                  ChoiceChip(
                    label: Text(t('Unread only', 'غير المقروءة فقط')),
                    selected: _unreadOnly,
                    onSelected:
                        _busy != null || state.failure == PollingFailure.denied
                        ? null
                        : (_) => setState(() {
                            _unreadOnly = true;
                            _pages = 1;
                            _notice = null;
                          }),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (_notice != null && state.failure != PollingFailure.denied)
                Semantics(
                  liveRegion: true,
                  child: Text(switch (_notice) {
                    'saved' => t(
                      'Update marked as read.',
                      'تم تحديد التحديث كمقروء.',
                    ),
                    'changed' => t(
                      'This update is no longer available. The inbox has been refreshed.',
                      'لم يعد هذا التحديث متاحًا. تم تحديث القائمة.',
                    ),
                    _ => t(
                      'This update could not be marked as read. Please refresh and try again.',
                      'تعذر تحديد هذا التحديث كمقروء. حدّث القائمة وحاول مجددًا.',
                    ),
                  }),
                ),
              if (state.failure != null)
                Semantics(
                  liveRegion: true,
                  child: Text(inboxFailure(state.failure!, ar)),
                ),
              if (data == null && state.failure == null)
                const Center(child: CircularProgressIndicator()),
              if (data != null) ...[
                Text(
                  '${t('Last refreshed', 'آخر تحديث')}: ${notificationTime(context, data.generatedAt)}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 16),
                if (data.notifications.isEmpty)
                  Text(t('You’re all caught up.', 'لا توجد تحديثات جديدة.')),
                for (final item in data.notifications)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Card(
                      color: item.readAt == null
                          ? const Color(0xfff0f8f4)
                          : Colors.white,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              notificationKind(item.kind, ar),
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              ar && item.clinic.nameAr.isNotEmpty
                                  ? item.clinic.nameAr
                                  : item.clinic.name,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              notificationTime(context, item.occurredAt),
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            const SizedBox(height: 16),
                            if (item.readAt == null)
                              OutlinedButton(
                                onPressed:
                                    _busy != null ||
                                        state.busy ||
                                        state.failure != null
                                    ? null
                                    : () => read(item, poller),
                                child: Text(
                                  _busy == item.id
                                      ? t(
                                          'Marking as read…',
                                          'جارٍ التحديد كمقروء…',
                                        )
                                      : t('Mark as read', 'تحديد كمقروء'),
                                ),
                              )
                            else
                              Text(t('Read', 'مقروء')),
                            const SizedBox(height: 12),
                            TextButton(
                              onPressed: _busy != null || state.failure != null
                                  ? null
                                  : () async {
                                      await Navigator.of(context).push(
                                        MaterialPageRoute<void>(
                                          settings: const RouteSettings(
                                            name: 'notification_context',
                                          ),
                                          builder: (_) =>
                                              NativeNotificationContextScreen(
                                                uid: widget.uid,
                                                clinicId: item.clinic.clinicId,
                                                appointmentId:
                                                    item.appointmentId,
                                              ),
                                        ),
                                      );
                                      if (mounted) {
                                        poller.refreshAfterChange();
                                        ref
                                            .read(
                                              notificationSummaryProvider(
                                                widget.uid,
                                              ),
                                            )
                                            .refreshAfterChange();
                                      }
                                    },
                              child: Text(
                                t(
                                  'View current appointment',
                                  'عرض الموعد الحالي',
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                if (data.nextAfter != null)
                  OutlinedButton(
                    onPressed: _busy != null || state.busy
                        ? null
                        : () => setState(() => _pages++),
                    child: Text(
                      t('Show more updates', 'عرض المزيد من التحديثات'),
                    ),
                  ),
              ],
              const SizedBox(height: 16),
              OutlinedButton(
                onPressed:
                    _busy != null ||
                        state.busy ||
                        state.failure == PollingFailure.denied
                    ? null
                    : poller.refresh,
                child: Text(t('Refresh updates', 'تحديث الإشعارات')),
              ),
            ],
          );
        },
      ),
    );
  }
}
