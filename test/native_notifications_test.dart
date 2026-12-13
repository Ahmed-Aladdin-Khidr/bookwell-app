import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:bookwell/core/analytics/native_usage.dart';
import 'package:bookwell/core/analytics/native_usage_provider.dart';
import 'package:bookwell/core/branding/bookwell_brand.dart';
import 'package:bookwell/core/i18n/app_language.dart';
import 'package:bookwell/core/network/api_providers.dart';
import 'package:bookwell/core/network/clinic_client.dart';
import 'package:bookwell/features/auth/data/auth_gateway.dart';
import 'package:bookwell/features/auth/data/auth_providers.dart';
import 'package:bookwell/features/profile/data/account_provider.dart';
import 'package:bookwell/features/notifications/presentation/native_notifications_screen.dart';
import 'package:bookwell_sdk/bookwell_sdk.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, TargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'native_appointments_test.dart' show AppointmentAdapter, slotId;
import 'native_directory_test.dart' show DirectoryLanguage;
import 'native_usage_test.dart' show MemoryUsagePreferences;

class InboxAdapter extends AppointmentAdapter {
  int reads = 0, inboxStatus = 200, readStatus = 200, contextStatus = 200;
  bool read = false;
  String kind = 'appointment_booked';
  Completer<void>? holdRead;
  Map<String, dynamic> get notification => {
    'id': 1,
    'kind': kind,
    'occurredAt': 1800000000000,
    'readAt': read ? 1800000001000 : null,
    'clinic': {
      'clinicId': 7,
      'name': 'Synthetic inbox clinic',
      'nameAr': 'عيادة الإشعارات التجريبية',
    },
    'appointmentId': slotId,
  };
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? stream,
    Future<void>? cancel,
  ) async {
    if (options.method == 'GET' &&
        options.uri.path.endsWith('/me/appointments/$slotId')) {
      requests.add(options);
      return ResponseBody.fromString(
        jsonEncode(
          contextStatus == 200
              ? appointment
              : {'code': 'forbidden', 'requestId': 'synthetic'},
        ),
        contextStatus,
        headers: {
          Headers.contentTypeHeader: ['application/json'],
        },
      );
    }
    if (!options.uri.path.contains('/me/notifications')) {
      return super.fetch(options, stream, cancel);
    }
    requests.add(options);
    Object body;
    int status;
    if (options.method == 'POST') {
      reads++;
      expectSync(options.uri.path, endsWith('/me/notifications/1/read'));
      expectSync(
        options.data is String
            ? jsonDecode(options.data as String)
            : options.data,
        {'confirmRead': true},
      );
      await holdRead?.future;
      status = readStatus;
      if (status == 200) read = true;
      body = status == 200
          ? notification
          : {'code': 'forbidden', 'requestId': 'synthetic'};
    } else {
      status = inboxStatus;
      body = status == 200
          ? {
              'notifications':
                  read && options.queryParameters['unreadOnly'] == true
                  ? []
                  : [notification],
              'unreadCount': read ? 0 : 1,
              'generatedAt': 1800000002000,
              'nextAfter': null,
              'refreshAfterSeconds': 30,
            }
          : {'code': 'forbidden', 'requestId': 'synthetic'};
    }
    return ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }
}

void main() {
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
    }
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String label) async {
    final target = find.text(label).first;
    if (target.evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        target,
        200,
        scrollable: find.byType(Scrollable).first,
      );
    }
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await settle(tester);
  }

  Future<NativeUsage> mount(
    WidgetTester tester,
    InboxAdapter adapter, {
    Stream<AuthIdentity?>? identities,
    String language = 'en',
    List<UsageBatch>? batches,
  }) async {
    final client = createClinicClient(
      () async => 'synthetic-token',
      transport: Dio()..httpClientAdapter = adapter,
    );
    final usage = NativeUsage(
      preferences: MemoryUsagePreferences()..enabled = batches != null,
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
        key: UniqueKey(),
        overrides: [
          clinicApiProvider('synthetic').overrideWith((ref) {
            ref.onDispose(() => client.dio.close(force: true));
            return client;
          }),
          accountProvider('synthetic').overrideWith(
            (ref) async =>
                Account(user: User.fromJson(adapter.profile), clinics: []),
          ),
          authIdentityProvider.overrideWith(
            (ref) =>
                identities ??
                Stream.value(
                  const AuthIdentity(uid: 'synthetic', verified: true),
                ),
          ),
          appLanguageProvider.overrideWith(() => DirectoryLanguage(language)),
          nativeUsageProvider.overrideWith((ref) async => usage),
        ],
        child: MaterialApp(
          theme: bookwellTheme(),
          locale: Locale(language),
          supportedLocales: const [Locale('en'), Locale('ar')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: const NativeNotificationsScreen(uid: 'synthetic'),
        ),
      ),
    );
    await settle(tester);
    return usage;
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await settle(tester);
  }

  testWidgets(
    'inbox list does not acknowledge; explicit read persists and refreshes unread total',
    (tester) async {
      final adapter = InboxAdapter();
      await mount(tester, adapter);
      expect(find.text('Synthetic inbox clinic'), findsOneWidget);
      expect(adapter.reads, 0);
      await tap(tester, 'Mark as read');
      expect(adapter.reads, 1);
      expect(adapter.read, isTrue);
      expect(find.text('Unread: 0'), findsOneWidget);
      expect(find.text('Update marked as read.'), findsOneWidget);
      expect(find.text('Mark as read'), findsNothing);
      await close(tester);
    },
  );
  testWidgets(
    'denied acknowledgement clears the private inbox instead of claiming read',
    (tester) async {
      final adapter = InboxAdapter()..readStatus = 403;
      await mount(tester, adapter);
      await tap(tester, 'Mark as read');
      expect(adapter.read, isFalse);
      expect(find.text('Synthetic inbox clinic'), findsNothing);
      expect(find.text('Update marked as read.'), findsNothing);
      expect(
        find.text(
          'Your access has changed. Sign in again or check with the clinic.',
        ),
        findsOneWidget,
      );
      await close(tester);
    },
  );
  testWidgets(
    'identity change clears private inbox and never acknowledges automatically',
    (tester) async {
      final identities = StreamController<AuthIdentity?>();
      addTearDown(identities.close);
      final adapter = InboxAdapter();
      await mount(tester, adapter, identities: identities.stream);
      identities.add(const AuthIdentity(uid: 'synthetic', verified: true));
      await settle(tester);
      expect(find.text('Synthetic inbox clinic'), findsOneWidget);
      identities.add(null);
      await settle(tester);
      expect(find.text('Synthetic inbox clinic'), findsNothing);
      expect(find.text('Sign in again to see your updates.'), findsOneWidget);
      expect(adapter.reads, 0);
      await close(tester);
    },
  );
  testWidgets(
    'opening current appointment reauthorizes without marking read and clears on denial',
    (tester) async {
      final adapter = InboxAdapter();
      await mount(tester, adapter);
      await tap(tester, 'View current appointment');
      expect(find.text('Synthetic public clinic'), findsOneWidget);
      expect(adapter.reads, 0);
      expect(
        adapter.requests.where(
          (r) => r.uri.path.endsWith('/me/appointments/$slotId'),
        ),
        hasLength(1),
      );
      adapter.contextStatus = 403;
      await tap(tester, 'Refresh appointment details');
      expect(find.text('Synthetic public clinic'), findsNothing);
      expect(
        find.text(
          'Your access has changed. Sign in again or check with the clinic.',
        ),
        findsOneWidget,
      );
      expect(
        adapter.requests.where((r) => r.uri.path.contains('/clinics/')),
        isEmpty,
      );
      await close(tester);
    },
  );
  testWidgets('Arabic inbox stays usable at 320 pixels with enlarged text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.platformDispatcher.textScaleFactorTestValue = 1.25;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final adapter = InboxAdapter();
    await mount(tester, adapter, language: 'ar');
    expect(find.text('عيادة الإشعارات التجريبية'), findsOneWidget);
    await tap(tester, 'تحديد كمقروء');
    expect(adapter.reads, 1);
    expect(find.text('تم تحديد التحديث كمقروء.'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await close(tester);
  });
  testWidgets(
    'pending read respects analytics opt-out while product acknowledgement completes',
    (tester) async {
      final adapter = InboxAdapter()..holdRead = Completer<void>();
      final batches = <UsageBatch>[];
      final service = await mount(tester, adapter, batches: batches);
      final target = find.text('Mark as read');
      await tester.ensureVisible(target);
      await tester.tap(target);
      await settle(tester);
      expect(adapter.reads, 1);
      expect(adapter.read, isFalse);
      await service.flush();
      await service.setEnabled(false);
      final delivered = batches.length;
      adapter.holdRead!.complete();
      await settle(tester);
      await service.flush();
      expect(adapter.read, isTrue);
      expect(find.text('Update marked as read.'), findsOneWidget);
      expect(batches.length, delivered);
      final encoded = jsonEncode(
        batches.map((batch) => batch.toJson()).toList(),
      );
      expect(encoded, isNot(contains('Synthetic')));
      expect(encoded, isNot(contains(slotId)));
      expect(encoded, isNot(contains('synthetic-token')));
      await close(tester);
    },
  );
  for (final language in ['en', 'ar']) {
    for (final kind in ['video_requested', 'video_admitted']) {
      testWidgets(
        '$kind uses $language copy with explicit acknowledgement and no automatic media request',
        (tester) async {
          tester.view.physicalSize = Size(language == 'ar' ? 320 : 390, 844);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          if (language == 'ar') {
            tester.platformDispatcher.textScaleFactorTestValue = 1.25;
            addTearDown(
              tester.platformDispatcher.clearTextScaleFactorTestValue,
            );
          }
          final adapter = InboxAdapter()..kind = kind;
          final batches = <UsageBatch>[];
          final service = await mount(
            tester,
            adapter,
            language: language,
            batches: batches,
          );
          final label = kind == 'video_requested'
              ? (language == 'ar'
                    ? 'طلب مريض استشارة فيديو'
                    : 'A patient requested a video consultation')
              : (language == 'ar'
                    ? 'يمكنك الانضمام إلى استشارة الفيديو'
                    : 'You can join your video consultation');
          expect(find.text(label), findsOneWidget);
          expect(adapter.reads, 0);
          expect(
            adapter.requests.where((r) => r.uri.path.contains('/video')),
            isEmpty,
          );
          await tap(tester, language == 'ar' ? 'تحديد كمقروء' : 'Mark as read');
          expect(adapter.reads, 1);
          await service.flush();
          final encoded = jsonEncode(
            batches.map((batch) => batch.toJson()).toList(),
          );
          for (final forbidden in [
            slotId,
            'Synthetic',
            'synthetic-token',
            kind,
          ]) {
            expect(encoded, isNot(contains(forbidden)));
          }
          expect(tester.takeException(), isNull);
          await close(tester);
        },
      );
    }
  }
}
