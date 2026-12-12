import 'dart:async';
import 'dart:convert';
import 'package:bookwell/core/analytics/native_usage.dart';
import 'package:bookwell/core/analytics/native_usage_provider.dart';
import 'package:bookwell/core/branding/bookwell_brand.dart';
import 'package:bookwell/core/i18n/app_language.dart';
import 'package:bookwell/core/network/api_providers.dart';
import 'package:bookwell/core/network/clinic_client.dart';
import 'package:bookwell/features/auth/data/auth_gateway.dart';
import 'package:bookwell/features/auth/data/auth_providers.dart';
import 'package:bookwell/features/appointments/data/clinic_arrival.dart';
import 'package:bookwell/features/appointments/presentation/native_appointments_screen.dart';
import 'package:bookwell_sdk/bookwell_sdk.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'native_appointments_test.dart' show AppointmentAdapter;
import 'native_directory_test.dart' show DirectoryLanguage;
import 'native_usage_test.dart' show MemoryUsagePreferences;

class ArrivalAdapter extends AppointmentAdapter {
  int arrivals = 0;
  bool failFirstArrival = false, holdArrival = false, arrivalCancelled = false;
  int? arrival;
  String? resultStatus;
  @override
  Map<String, dynamic> get appointment => {
    ...super.appointment,
    'startsAt': DateTime.now().millisecondsSinceEpoch,
    'endsAt': DateTime.now()
        .add(const Duration(minutes: 30))
        .millisecondsSinceEpoch,
    'arrivalRequestedAt': arrival,
    'checkedInAt': null,
  };
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? stream,
    Future<void>? cancel,
  ) async {
    if (!options.uri.path.endsWith('/arrival')) {
      return super.fetch(options, stream, cancel);
    }
    requests.add(options);
    arrivals++;
    final body = options.data is String
        ? jsonDecode(options.data)
        : options.data;
    expect(body, {'confirmPresent': true});
    expect(options.headers['Authorization'], 'Bearer synthetic-token');
    if (holdArrival) {
      unawaited(cancel?.then((_) => arrivalCancelled = true));
      return Completer<ResponseBody>().future;
    }
    final failed = failFirstArrival && arrivals == 1;
    if (!failed) {
      arrival ??= DateTime.now().millisecondsSinceEpoch;
      status = resultStatus ?? status;
    }
    return ResponseBody.fromString(
      jsonEncode(
        failed
            ? {'code': 'PRIVATE provider detail', 'requestId': 'synthetic'}
            : appointment,
      ),
      failed ? 503 : 200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }
}

void main() {
  WidgetController.hitTestWarningShouldBeFatal = true;
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
    }
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder target) async {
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

  Future<void> mount(
    WidgetTester tester,
    ArrivalAdapter adapter, {
    String language = 'en',
    double scale = 1,
    NativeUsage? usage,
  }) async {
    final client = createClinicClient(
      () async => 'synthetic-token',
      transport: Dio()..httpClientAdapter = adapter,
    );
    final service =
        usage ??
        NativeUsage(
          preferences: MemoryUsagePreferences()..enabled = false,
          platform: UsageEventPlatformEnum.android,
          language: () => UsageEventLanguageEnum.en,
          device: () => UsageEventDeviceEnum.mobile,
          send: (_) async {},
        );
    if (usage == null) {
      await service.initialize();
      addTearDown(service.dispose);
    }
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          clinicApiProvider('synthetic').overrideWith((ref) => client),
          authIdentityProvider.overrideWith(
            (ref) => Stream.value(
              const AuthIdentity(uid: 'synthetic', verified: true),
            ),
          ),
          appLanguageProvider.overrideWith(() => DirectoryLanguage(language)),
          nativeUsageProvider.overrideWith((ref) async => service),
        ],
        child: MaterialApp(
          theme: bookwellTheme(),
          locale: Locale(language),
          supportedLocales: const [Locale('en'), Locale('ar')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: const NativeAppointmentsScreen(),
        ),
      ),
    );
    await settle(tester);
  }

  test(
    'clinic arrival eligibility follows local dates across UTC and rejects other appointment states',
    () {
      final base = ArrivalAdapter().appointment;
      final starts = DateTime.parse(
        '2026-12-13T08:00:00Z',
      ).millisecondsSinceEpoch;
      final item = PatientAppointment.fromJson({...base, 'startsAt': starts});
      expect(
        canRequestClinicArrival(
          item,
          now: DateTime.parse('2026-12-12T23:30:00Z'),
        ),
        isTrue,
      );
      expect(
        canRequestClinicArrival(
          item,
          now: DateTime.parse('2026-12-12T20:00:00Z'),
        ),
        isFalse,
      );
      for (final extra in [
        {'kind': 'video'},
        {'status': 'cancelled'},
        {'arrivalRequestedAt': starts},
        {'checkedInAt': starts},
        {'practitionerAvailable': false},
      ]) {
        expect(
          canRequestClinicArrival(
            PatientAppointment.fromJson({...base, ...extra}),
          ),
          isFalse,
        );
      }
    },
  );
  testWidgets(
    'native arrival requires confirmation and stays booked until reception confirms',
    (tester) async {
      final adapter = ArrivalAdapter();
      await mount(tester, adapter);
      await tap(tester, find.widgetWithText(FilledButton, "I'm at the clinic"));
      expect(adapter.arrivals, 0);
      await tap(tester, find.text('Not yet'));
      expect(adapter.arrivals, 0);
      await tap(tester, find.widgetWithText(FilledButton, "I'm at the clinic"));
      await tap(tester, find.text('Send arrival request'));
      expect(adapter.arrivals, 1);
      expect(find.text('Booked'), findsOneWidget);
      expect(find.text('Checked in'), findsNothing);
      expect(
        find.text('Waiting for reception to confirm your arrival.'),
        findsOneWidget,
      );
    },
  );
  testWidgets(
    'native arrival failure can retry and a cancelled reply is never labelled arrived',
    (tester) async {
      final adapter = ArrivalAdapter()..failFirstArrival = true;
      await mount(tester, adapter);
      await tap(tester, find.widgetWithText(FilledButton, "I'm at the clinic"));
      await tap(tester, find.text('Send arrival request'));
      expect(find.textContaining('Your appointment is kept'), findsOneWidget);
      expect(find.textContaining('PRIVATE provider'), findsNothing);
      adapter.resultStatus = 'cancelled';
      await tap(tester, find.widgetWithText(FilledButton, "I'm at the clinic"));
      await tap(tester, find.text('Send arrival request'));
      expect(adapter.arrivals, 2);
      expect(
        find.textContaining('Your appointment has changed'),
        findsOneWidget,
      );
      expect(find.textContaining('Arrival sent to reception'), findsNothing);
    },
  );
  testWidgets(
    'Arabic enlarged native arrival keeps an explicit separate reception confirmation',
    (tester) async {
      final adapter = ArrivalAdapter();
      await mount(tester, adapter, language: 'ar', scale: 1.25);
      await tap(tester, find.widgetWithText(FilledButton, 'أنا في العيادة'));
      await tap(tester, find.text('إرسال طلب الوصول'));
      expect(find.text('في انتظار تأكيد الاستقبال لوصولك.'), findsOneWidget);
      expect(find.text('محجوز'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('closing native arrival aborts an outstanding request', (
    tester,
  ) async {
    final adapter = ArrivalAdapter()..holdArrival = true;
    await mount(tester, adapter);
    await tap(tester, find.widgetWithText(FilledButton, "I'm at the clinic"));
    await tester.tap(find.text('Send arrival request'));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
    }
    expect(adapter.arrivals, 1);
    await tester.pumpWidget(const SizedBox.shrink());
    await settle(tester);
    expect(adapter.arrivalCancelled, isTrue);
  });
  testWidgets(
    'native arrival outcome metrics exclude details and opt-out stops retry events',
    (tester) async {
      final batches = <UsageBatch>[],
          service = NativeUsage(
            preferences: MemoryUsagePreferences(),
            platform: defaultTargetPlatform == TargetPlatform.iOS
                ? UsageEventPlatformEnum.ios
                : UsageEventPlatformEnum.android,
            language: () => UsageEventLanguageEnum.en,
            device: () => UsageEventDeviceEnum.mobile,
            send: (batch) async {
              batches.add(batch);
            },
          );
      await service.initialize();
      addTearDown(service.dispose);
      final adapter = ArrivalAdapter()..failFirstArrival = true;
      await mount(tester, adapter, usage: service);
      await tap(tester, find.widgetWithText(FilledButton, "I'm at the clinic"));
      await tap(tester, find.text('Send arrival request'));
      await service.flush();
      final events = batches.expand((batch) => batch.events).toList();
      expect(
        events.any(
          (event) =>
              event.action == UsageEventActionEnum.requestArrival &&
              event.outcome == UsageEventOutcomeEnum.unavailable,
        ),
        isTrue,
      );
      final encoded = jsonEncode(
        events.map((event) => event.toJson()).toList(),
      );
      for (final secret in [
        'synthetic@',
        'Synthetic',
        'Africa/Cairo',
        'synthetic-token',
        'PRIVATE provider',
      ]) {
        expect(encoded, isNot(contains(secret)));
      }
      await service.setEnabled(false);
      final before = batches.length;
      await tap(tester, find.widgetWithText(FilledButton, "I'm at the clinic"));
      await tap(tester, find.text('Send arrival request'));
      await service.flush();
      expect(adapter.arrivals, 2);
      expect(batches.length, before);
    },
  );
}
