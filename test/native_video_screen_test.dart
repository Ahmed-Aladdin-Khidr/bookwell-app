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
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'native_directory_test.dart' show DirectoryLanguage;
import 'native_usage_test.dart' show MemoryUsagePreferences;
import 'native_video_gateway_test.dart' show room;

class ScreenGateway extends NativeVideoGateway {
  ScreenGateway()
    : super(BookwellSdk().getVideoApi(), appointmentId: 'appointment-a');
  int requests = 0;
  Completer<void>? hold;
  @override
  Future<VideoSession> request(String id, CancelToken cancel) async {
    requests++;
    await hold?.future;
    return VideoSession.fromJson(room());
  }
}

void main() {
  Future<NativeUsage> mount(
    WidgetTester tester,
    ScreenGateway gateway, {
    String language = 'en',
    Stream<AuthIdentity?>? identities,
    List<UsageBatch>? batches,
  }) async {
    final usage = NativeUsage(
      preferences: MemoryUsagePreferences(),
      platform: UsageEventPlatformEnum.android,
      language: () => UsageEventLanguageEnum.en,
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
              load: (_) async => null,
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
          home: const NativeVideoScreen(
            uid: 'synthetic',
            appointmentId: 'appointment-a',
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
}
