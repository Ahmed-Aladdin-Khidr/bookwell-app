import 'package:bookwell_sdk/bookwell_sdk.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import '../../../core/analytics/native_usage_provider.dart';
import '../../../core/analytics/native_usage_actions.dart';
import '../../../core/network/api_providers.dart';
import '../../../core/polling/native_foreground_poller.dart';
import '../../profile/data/account_provider.dart';
import 'video_gateway.dart';
part 'video_providers.g.dart';

@riverpod
NativeVideoGateway nativeVideoGateway(
  Ref ref,
  String uid,
  String appointmentId,
  int? clinicId,
) => NativeVideoGateway(
  ref.watch(clinicApiProvider(uid)).getVideoApi(),
  appointmentId: appointmentId,
  clinicId: clinicId,
);

/// UID-scoped, foreground-only status reads; no microphone or camera side effects.
@riverpod
NativeForegroundPoller<VideoSession?> nativeVideoRoom(
  Ref ref,
  String uid,
  String appointmentId,
  int? clinicId,
) {
  final gateway = ref.watch(
    nativeVideoGatewayProvider(uid, appointmentId, clinicId),
  );
  final account = ref.watch(accountProvider(uid).future);
  final poller = NativeForegroundPoller<VideoSession?>(
    interval: const Duration(seconds: 3),
    begin: (_) => (_) {},
    load: (cancel) => loadNative(ref, UsageEventScreenEnum.video, () async {
      await account;
      if (cancel.isCancelled) throw cancel.cancelError!;
      return gateway.load(cancel);
    }),
    terminal: (room) =>
        room?.state == VideoSessionStateEnum.ended ||
        room?.state == VideoSessionStateEnum.expired,
  );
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
  return poller;
}
