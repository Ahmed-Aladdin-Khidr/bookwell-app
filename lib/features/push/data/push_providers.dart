import 'dart:async';
import 'dart:io';
import 'package:firebase_messaging/firebase_messaging.dart';
import '../../../core/i18n/app_language.dart';
import '../../notifications/data/notification_providers.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_providers.dart';
import '../domain/push_controller.dart';
import 'push_adapters.dart';

final nativePushControllerProvider = Provider<NativePushController>(
  (ref) => NativePushController(
    store: SharedPushStore(),
    device: FirebasePushDevice(),
    currentActor: () => FirebaseAuth.instance.currentUser?.uid,
    newId: pushUuid,
  ),
);
final nativePushBackendProvider = Provider.family<PushBackend, String>(
  (ref, uid) => SdkPushBackend(ref.watch(clinicApiProvider(uid)).getPushApi()),
);

// The lifecycle subscribes only after verified sign-in, and never creates a token.
final nativePushLifecycleProvider = StreamProvider.autoDispose.family<int, String>((
  ref,
  uid,
) {
  if (!Platform.isAndroid) return const Stream<int>.empty();
  final events = StreamController<int>();
  var disposed = false, sequence = 0;
  final service = FirebaseMessaging.instance;
  void refresh() {
    if (disposed || FirebaseAuth.instance.currentUser?.uid != uid) return;
    ref.invalidate(notificationSummaryProvider(uid));
    ref.invalidate(notificationInboxProvider);
  }

  void open() {
    if (disposed || FirebaseAuth.instance.currentUser?.uid != uid) return;
    refresh();
    events.add(++sequence);
  }

  // Token-based HTTP v1 backend; newer FID registration is a separate contract.
  // ignore: deprecated_member_use
  final rotation = service.onTokenRefresh.listen((_) async {
    if (disposed || FirebaseAuth.instance.currentUser?.uid != uid) return;
    try {
      await ref
          .read(nativePushControllerProvider)
          .rotate(
            uid,
            ref.read(nativePushBackendProvider(uid)),
            ref.read(appLanguageProvider),
          );
    } catch (_) {
      /* Existing in-app inbox remains the source of truth. */
    }
  });
  final foreground = FirebaseMessaging.onMessage.listen((_) => refresh());
  final opened = FirebaseMessaging.onMessageOpenedApp.listen((_) => open());
  service.getInitialMessage().then((message) {
    if (message != null) open();
  }, onError: (Object _) {});
  ref.onDispose(() {
    disposed = true;
    rotation.cancel();
    foreground.cancel();
    opened.cancel();
    events.close();
  });
  return events.stream;
});
