import 'dart:async';
import 'package:bookwell/core/analytics/native_usage.dart';
import 'package:bookwell/core/analytics/native_usage_provider.dart';
import 'package:bookwell/core/branding/bookwell_brand.dart';
import 'package:bookwell/core/i18n/app_language.dart';
import 'package:bookwell/core/polling/native_foreground_poller.dart';
import 'package:bookwell/features/auth/data/auth_gateway.dart';
import 'package:bookwell/features/auth/data/auth_providers.dart';
import 'package:bookwell/features/video/data/video_gateway.dart';
import 'package:bookwell/features/video/data/video_providers.dart';
import 'package:bookwell/features/video/presentation/native_video_screen.dart';
import 'package:bookwell_sdk/bookwell_sdk.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:bookwell/features/video/domain/native_peer_call.dart';
import 'native_peer_call_test.dart' show TestStream, TestTrack;
import 'native_directory_test.dart' show DirectoryLanguage;
import 'native_usage_test.dart' show MemoryUsagePreferences;
import 'native_video_gateway_test.dart' show room;

class ScreenGateway extends NativeVideoGateway {
  ScreenGateway()
    : super(BookwellSdk().getVideoApi(), appointmentId: 'appointment-a');
  int requests = 0, ends = 0;
  @override
  Future<VideoSession> end(String id, String epoch, CancelToken cancel) async {
    ends++;
    return VideoSession.fromJson(room(state: "ended"));
  }

  Completer<void>? hold;
  @override
  Future<VideoSession> request(String id, CancelToken cancel) async {
    requests++;
    await hold?.future;
    return VideoSession.fromJson(room());
  }
}

class ScreenRenderer extends RTCVideoRenderer {
  MediaStream? stream;
  int disposals = 0;
  @override
  Future<void> initialize() async {}
  @override
  MediaStream? get srcObject => stream;
  @override
  set srcObject(MediaStream? value) {
    stream = value;
    notifyListeners();
  }

  @override
  Future<void> dispose() async {
    disposals++;
    await super.dispose();
  }
}

class ControlStream extends TestStream {
  final camera = TestTrack();
  @override
  List<MediaStreamTrack> getVideoTracks() => [camera];
  @override
  List<MediaStreamTrack> getTracks() => [track, camera];
}

class ScreenCall extends NativePeerCall {
  ScreenCall(super.gateway, {required super.onState, required super.onStreams});
  final mediaStream = ControlStream();
  int stops = 0;
  @override
  Future<void> start(VideoSession room, {required bool audioOnly}) async {
    onStreams(mediaStream, null);
    onState(NativeCallPhase.connected, null);
  }

  @override
  void mute(bool muted) {
    mediaStream.track.enabled = !muted;
  }

  @override
  void pauseCamera(bool paused) {
    mediaStream.camera.enabled = !paused;
  }

  @override
  Future<void> stop() async {
    stops++;
    for (final track in mediaStream.getTracks()) {
      await track.stop();
    }
    onStreams(null, null);
    onState(NativeCallPhase.ended, null);
  }
}

void main() {
  Future<NativeUsage> mount(
    WidgetTester tester,
    ScreenGateway gateway, {
    String language = 'en',
    Stream<AuthIdentity?>? identities,
    List<UsageBatch>? batches,
    VideoSession? initial,
    NativeCallFactory? callFactory,
    RTCVideoRenderer Function()? rendererFactory,
  }) async {
    final usage = NativeUsage(
      preferences: MemoryUsagePreferences(),
      platform: defaultTargetPlatform == TargetPlatform.iOS
          ? UsageEventPlatformEnum.ios
          : UsageEventPlatformEnum.android,
      language: () => language == 'ar'
          ? UsageEventLanguageEnum.ar
          : UsageEventLanguageEnum.en,
      device: () => UsageEventDeviceEnum.mobile,
      send: (batch) async {
        batches?.add(batch);
      },
    );
    await usage.initialize();
    addTearDown(usage.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authIdentityProvider.overrideWith(
            (ref) =>
                identities ??
                Stream.value(
                  const AuthIdentity(uid: 'synthetic', verified: true),
                ),
          ),
          appLanguageProvider.overrideWith(() => DirectoryLanguage(language)),
          nativeUsageProvider.overrideWith((ref) async {
            ref.onDispose(usage.dispose);
            return usage;
          }),
          nativeVideoGatewayProvider(
            'synthetic',
            'appointment-a',
            null,
          ).overrideWith((ref) => gateway),
          nativeVideoRoomProvider(
            'synthetic',
            'appointment-a',
            null,
          ).overrideWith((ref) {
            final poller = NativeForegroundPoller<VideoSession?>(
              load: (_) async => initial,
              begin: (_) => (_) {},
            );
            ref.onDispose(poller.dispose);
            poller.start();
            return poller;
          }),
        ],
        child: MaterialApp(
          theme: bookwellTheme(),
          locale: Locale(language),
          supportedLocales: const [Locale('en'), Locale('ar')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: NativeVideoScreen(
            uid: 'synthetic',
            appointmentId: 'appointment-a',
            callFactory: callFactory,
            rendererFactory: rendererFactory,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return usage;
  }

  testWidgets(
    'initial auth resolves; request requires confirmation and cancel never writes',
    (tester) async {
      final gateway = ScreenGateway();
      await mount(tester, gateway);
      expect(find.text('Request consultation'), findsOneWidget);
      expect(gateway.requests, 0);
      await tester.tap(find.text('Request consultation'));
      await tester.pumpAndSettle();
      expect(gateway.requests, 0);
      await tester.tap(find.text('Go back'));
      await tester.pumpAndSettle();
      expect(gateway.requests, 0);
      await tester.tap(find.text('Request consultation'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirm'));
      await tester.pumpAndSettle();
      expect(gateway.requests, 1);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    },
  );
  testWidgets(
    'narrow Arabic screen clears controls after identity revocation',
    (tester) async {
      tester.view.physicalSize = const Size(320, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final identities = StreamController<AuthIdentity?>();
      addTearDown(identities.close);
      identities.add(const AuthIdentity(uid: 'synthetic', verified: true));
      final gateway = ScreenGateway();
      await mount(
        tester,
        gateway,
        language: 'ar',
        identities: identities.stream,
      );
      expect(find.text('اطلب الاستشارة'), findsOneWidget);
      expect(tester.takeException(), isNull);
      identities.add(null);
      await tester.pumpAndSettle();
      expect(find.text('اطلب الاستشارة'), findsNothing);
      expect(gateway.requests, 0);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    },
  );
  testWidgets(
    'request cancellation and success emit only fixed video categories',
    (tester) async {
      final batches = <UsageBatch>[], gateway = ScreenGateway();
      final usage = await mount(tester, gateway, batches: batches);
      await tester.tap(find.text('Request consultation'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Go back'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Request consultation'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirm'));
      await tester.pumpAndSettle();
      await usage.flush();
      final events = batches.expand((batch) => batch.events).toList();
      expect(
        events
            .where((e) => e.event == UsageEventEventEnum.actionAttempt)
            .length,
        2,
      );
      expect(
        events.any((e) => e.outcome == UsageEventOutcomeEnum.cancelled),
        isTrue,
      );
      expect(
        events.any((e) => e.event == UsageEventEventEnum.actionSuccess),
        isTrue,
      );
      expect(
        events.every(
          (e) =>
              e.screen == UsageEventScreenEnum.video &&
              e.action == UsageEventActionEnum.requestVideo,
        ),
        isTrue,
      );
      expect(
        events.map((e) => e.toJson()).toString(),
        isNot(contains('appointment-a')),
      );
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    },
  );
  testWidgets(
    'opting out while request is pending suppresses its late outcome',
    (tester) async {
      final batches = <UsageBatch>[],
          gateway = ScreenGateway()..hold = Completer<void>();
      final usage = await mount(tester, gateway, batches: batches);
      await tester.tap(find.text('Request consultation'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirm'));
      await tester.pump();
      await usage.setEnabled(false);
      gateway.hold!.complete();
      await tester.pumpAndSettle();
      await usage.flush();
      expect(gateway.requests, 1);
      expect(batches, isEmpty);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    },
  );
  Future<void> tap(WidgetTester tester, String label) async {
    final target = find.text(label);
    if (target.evaluate().isEmpty) await tester.scrollUntilVisible(target, 200);
    await tester.ensureVisible(target);
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  testWidgets(
    'joined screen controls change media and emit only fixed outcome categories',
    (tester) async {
      final batches = <UsageBatch>[], gateway = ScreenGateway();
      late ScreenCall call;
      final usage = await mount(
        tester,
        gateway,
        batches: batches,
        initial: VideoSession.fromJson(room(state: 'admitted')),
        rendererFactory: () => ScreenRenderer(),
        callFactory: (gateway, {required onState, required onStreams}) =>
            call = ScreenCall(gateway, onState: onState, onStreams: onStreams),
      );
      await tap(tester, 'Join with camera');
      await tap(tester, 'Confirm');
      await tap(tester, 'Mute');
      expect(call.mediaStream.track.enabled, isFalse);
      await tap(tester, 'Unmute');
      expect(call.mediaStream.track.enabled, isTrue);
      await tap(tester, 'Pause camera');
      expect(call.mediaStream.camera.enabled, isFalse);
      await tap(tester, 'Resume camera');
      expect(call.mediaStream.camera.enabled, isTrue);
      await usage.flush();
      final controls = batches
          .expand((b) => b.events)
          .where(
            (e) => [
              UsageEventActionEnum.muteMicrophone,
              UsageEventActionEnum.unmuteMicrophone,
              UsageEventActionEnum.pauseCamera,
              UsageEventActionEnum.resumeCamera,
            ].contains(e.action),
          )
          .toList();
      expect(
        controls
            .where((e) => e.event == UsageEventEventEnum.actionSuccess)
            .length,
        4,
      );
      expect(
        controls.every((e) => e.screen == UsageEventScreenEnum.video),
        isTrue,
      );
      expect(
        controls.map((e) => e.toJson()).toString(),
        isNot(contains('appointment-a')),
      );
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      expect(call.stops, 1);
      expect(gateway.ends, 1);
    },
  );
  testWidgets('backgrounding a joined screen stops media and ends once', (
    tester,
  ) async {
    final gateway = ScreenGateway(), renderers = <ScreenRenderer>[];
    late ScreenCall call;
    await mount(
      tester,
      gateway,
      initial: VideoSession.fromJson(room(state: 'admitted')),
      rendererFactory: () {
        final renderer = ScreenRenderer();
        renderers.add(renderer);
        return renderer;
      },
      callFactory: (gateway, {required onState, required onStreams}) =>
          call = ScreenCall(gateway, onState: onState, onStreams: onStreams),
    );
    await tap(tester, 'Join with audio');
    await tap(tester, 'Confirm');
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    // Live integration bindings cannot settle frames while paused. Observe the
    // asynchronous cleanup directly, then resume before the next frame pump.
    await tester.runAsync(() async {
      final deadline = DateTime.now().add(const Duration(seconds: 2));
      while (DateTime.now().isBefore(deadline) &&
          (gateway.ends != 1 || !renderers.every((r) => r.disposals == 1))) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    });
    expect(call.stops, 1);
    expect(call.mediaStream.track.stops, 1);
    expect(gateway.ends, 1);
    expect(renderers.every((r) => r.disposals == 1), isTrue);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    expect(gateway.ends, 1);
  });
}
