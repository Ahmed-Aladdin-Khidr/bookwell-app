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
import 'package:bookwell/features/profile/data/account_provider.dart';
import 'package:bookwell/features/queue/data/queue_providers.dart';
import 'package:bookwell/features/queue/presentation/native_queue_screen.dart';
import 'package:bookwell/features/queue/presentation/native_staff_queue_screen.dart';
import 'package:bookwell_sdk/bookwell_sdk.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'native_appointments_test.dart' show AppointmentAdapter, slotId, slug;
import 'native_directory_test.dart' show DirectoryLanguage;
import 'native_reception_test.dart' show receptionClinic;
import 'native_usage_test.dart' show MemoryUsagePreferences;

class QueueAdapter extends AppointmentAdapter {
  bool deny = false, replay = false;
  Completer<void>? holdAction;
  int reads = 0;
  final writes = <String>[];
  Map<String, dynamic> get totals => {
    'clinicDay': '2026-12-13',
    'waiting': status == 'checked_in' ? 1 : 0,
    'inConsultation': status == 'in_consultation' ? 1 : 0,
    'generatedAt': DateTime.now().millisecondsSinceEpoch,
    'refreshAfterSeconds': 15,
  };
  Map<String, dynamic> get row => {
    'appointment': {
      ...appointment,
      'startsAt': DateTime.now().millisecondsSinceEpoch,
      'endsAt': DateTime.now()
          .add(const Duration(minutes: 30))
          .millisecondsSinceEpoch,
      'arrivalRequestedAt': DateTime.now().millisecondsSinceEpoch,
      'checkedInAt': status == 'scheduled'
          ? null
          : DateTime.now().millisecondsSinceEpoch,
    },
    'patient': {
      'name': 'PRIVATE queue patient',
      'email': 'private@example.invalid',
      'phone': '+20123456789',
    },
    'canManageConsultation': true,
  };
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? stream,
    Future<void>? cancel,
  ) async {
    final path = options.uri.path;
    if (!path.endsWith('/queue') &&
        !path.contains('/consultation/') &&
        !path.endsWith('/check-in')) {
      return super.fetch(options, stream, cancel);
    }
    requests.add(options);
    Object body;
    var code = 200;
    final public = path.contains('/directory/');
    expectSync(
      options.headers['Authorization'],
      public ? isNull : 'Bearer synthetic-token',
    );
    if (options.method == 'GET') {
      reads++;
      if (deny) {
        code = 403;
        body = {'code': 'staff_required', 'requestId': 'synthetic'};
      } else if (public) {
        body = totals;
      } else if (path.startsWith('/v1/me/')) {
        body = {
          'queue': totals,
          'status': 'checked_in',
          'position': 2,
          'practitionerAvailable': true,
          'clinicianInConsultation': false,
          'isCurrentClinicDay': true,
        };
      } else {
        expectSync(options.queryParameters['limit'], 20);
        body = {
          'queue': totals,
          'arrivalRequests': status == 'scheduled' ? 1 : 0,
          'appointments': status == 'completed' ? [] : [row],
          'nextAfter': null,
        };
      }
    } else {
      final expected = path.endsWith('/check-in')
          ? {'confirmPresent': true, 'patientPhone': '+20123456789'}
          : path.endsWith('/start')
          ? {'confirmStart': true}
          : {'confirmComplete': true};
      final input = options.data is String
          ? jsonDecode(options.data as String)
          : options.data;
      expectSync(input, expected);
      writes.add(path.split('/').last);
      if (holdAction != null) await holdAction!.future;
      status = replay
          ? 'completed'
          : path.endsWith('/check-in')
          ? 'checked_in'
          : path.endsWith('/start')
          ? 'in_consultation'
          : 'completed';
      body = row;
    }
    return ResponseBody.fromString(
      jsonEncode(body),
      code,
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
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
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

  Future<NativeUsage> mount(
    WidgetTester tester,
    QueueAdapter adapter, {
    String language = 'en',
    double scale = 1,
    String mode = 'staff',
    Stream<AuthIdentity?>? identities,
    List<UsageBatch>? batches,
  }) async {
    final client = createClinicClient(
          () async => 'synthetic-token',
          transport: Dio()..httpClientAdapter = adapter,
        ),
        clinic = receptionClinic(role: 'practitioner', owner: true);
    final service = NativeUsage(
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
    await service.initialize();
    addTearDown(service.dispose);
    final account = Account(
      user: User.fromJson(adapter.profile),
      clinics: [clinic],
    );
    final public = PublicClinic.fromJson({
      'clinicId': 7,
      'slug': slug,
      'timezone': 'Africa/Cairo',
      'profile': {
        'name': 'Synthetic clinic',
        'nameAr': 'عيادة تجريبية',
        'specialty': 'General medicine',
        'specialtyAr': 'طب عام',
        'location': 'Synthetic city',
        'locationAr': 'مدينة تجريبية',
        'description': '',
        'descriptionAr': '',
        'publicPhone': '',
        'publicEmail': '',
      },
    });
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          clinicApiProvider('synthetic').overrideWith((ref) {
            ref.onDispose(() => client.dio.close(force: true));
            return client;
          }),
          publicQueueApiProvider.overrideWith((ref) {
            ref.onDispose(() => client.dio.close(force: true));
            return client.getQueueApi();
          }),
          accountProvider('synthetic').overrideWith((ref) async => account),
          authIdentityProvider.overrideWith(
            (ref) =>
                identities ??
                Stream.value(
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
          home: mode == 'public'
              ? NativePublicQueueScreen(clinic: public)
              : mode == 'patient'
              ? NativePatientQueueScreen(
                  uid: 'synthetic',
                  appointment: PatientAppointment.fromJson(adapter.appointment),
                )
              : NativeStaffQueueScreen(uid: 'synthetic', clinic: clinic),
        ),
      ),
    );
    await settle(tester);
    return service;
  }

  testWidgets(
    'native staff verifies presence, starts and completes consultation through exact generated consent bodies',
    (tester) async {
      final adapter = QueueAdapter(), batches = <UsageBatch>[];
      final usage = await mount(tester, adapter, batches: batches);
      await tap(tester, find.text('Check in patient'));
      await tap(tester, find.text('Confirm'));
      expect(adapter.writes, isEmpty);
      expect(
        find.text(
          'Enter the matching patient phone and verify physical presence.',
        ),
        findsOneWidget,
      );
      await tester.enterText(
        find.byKey(const Key("queue-contact-phone")),
        "+٢٠١٢٣٤٥٦٧٨٩",
      );
      tester.testTextInput.hide();
      await settle(tester);
      await tap(tester, find.byType(CheckboxListTile));
      await tap(tester, find.text('Confirm'));
      expect(adapter.status, 'checked_in');
      await tap(tester, find.text('Start consultation'));
      await tap(tester, find.text('Confirm'));
      expect(adapter.status, 'in_consultation');
      await tap(tester, find.text('Complete consultation'));
      await tap(tester, find.text('Confirm'));
      expect(adapter.status, 'completed');
      expect(adapter.writes, ['check-in', 'start', 'complete']);
      expect(
        find.text('No patients awaiting action at the clinic.'),
        findsOneWidget,
      );
      await usage.flush();
      final events = batches.expand((b) => b.events);
      for (final action in [
        UsageEventActionEnum.confirmArrival,
        UsageEventActionEnum.startConsultation,
        UsageEventActionEnum.completeConsultation,
      ]) {
        expect(
          events.any(
            (e) =>
                e.action == action &&
                e.outcome == UsageEventOutcomeEnum.success,
          ),
          true,
        );
      }
      final encoded = jsonEncode(batches);
      for (final value in [
        'PRIVATE',
        'private@',
        slotId,
        'Africa/Cairo',
        '+201234',
      ]) {
        expect(encoded.contains(value), false);
      }
      await tester.pumpWidget(const SizedBox.shrink());
      await settle(tester);
    },
  );
  testWidgets(
    'native public browsing is bearer free and own position never reveals staff contacts',
    (tester) async {
      final adapter = QueueAdapter();
      await mount(tester, adapter, mode: 'public');
      expect(find.text('PRIVATE queue patient'), findsNothing);
      expect(
        adapter.requests
            .where((r) => r.uri.path.contains('/directory/'))
            .every((r) => r.headers['Authorization'] == null),
        true,
      );
      await mount(tester, adapter, mode: 'patient');
      expect(
        find.text('Your place in your clinician’s waiting queue: 2'),
        findsOneWidget,
      );
      expect(find.text('PRIVATE queue patient'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
      await settle(tester);
    },
  );
  testWidgets(
    'native staff permission failure clears private rows after refresh',
    (tester) async {
      final adapter = QueueAdapter();
      await mount(tester, adapter);
      expect(find.text('PRIVATE queue patient'), findsOneWidget);
      adapter.deny = true;
      await tap(tester, find.text('Refresh queue'));
      expect(find.text('PRIVATE queue patient'), findsNothing);
      expect(find.textContaining('Your access has changed.'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await settle(tester);
    },
  );
  testWidgets(
    'native open confirmation removes private data immediately when identity changes',
    (tester) async {
      final adapter = QueueAdapter(),
          identities = StreamController<AuthIdentity?>();
      addTearDown(identities.close);
      await mount(tester, adapter, identities: identities.stream);
      identities.add(const AuthIdentity(uid: 'synthetic', verified: true));
      await settle(tester);
      await tap(tester, find.text('Check in patient'));
      expect(find.text('PRIVATE queue patient'), findsWidgets);
      identities.add(null);
      await settle(tester);
      expect(find.text('PRIVATE queue patient'), findsNothing);
      expect(find.text('Confirm'), findsNothing);
      expect(adapter.writes, isEmpty);
      await tester.pumpWidget(const SizedBox.shrink());
      await settle(tester);
    },
  );
  testWidgets(
    'native Arabic queue supports narrow enlarged text without overflow',
    (tester) async {
      tester.view.physicalSize = const Size(320, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await mount(tester, QueueAdapter(), language: 'ar', scale: 1.25);
      expect(find.text('مكتب العيادة المباشر'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tap(tester, find.text('تسجيل وصول المريض'));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await settle(tester);
    },
  );
  testWidgets(
    'native pending consultation respects analytics opt-out while the clinical action still completes',
    (tester) async {
      final adapter = QueueAdapter()..status = 'checked_in',
          batches = <UsageBatch>[];
      final service = await mount(tester, adapter, batches: batches);
      await tap(tester, find.text('Start consultation'));
      adapter.holdAction = Completer<void>();
      await tester.tap(find.text('Confirm'));
      await settle(tester);
      expect(adapter.writes, ['start']);
      await service.flush();
      await service.setEnabled(false);
      final count = batches.length;
      adapter.holdAction!.complete();
      await settle(tester);
      await service.flush();
      expect(adapter.status, 'in_consultation');
      expect(batches.length, count);
      expect(find.text('Complete consultation'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await settle(tester);
    },
  );
  testWidgets(
    'native changed consultation replay records conflict without claiming a successful start',
    (tester) async {
      final adapter = QueueAdapter()
            ..status = 'checked_in'
            ..replay = true,
          batches = <UsageBatch>[];
      final usage = await mount(tester, adapter, batches: batches);
      await tap(tester, find.text('Start consultation'));
      await tap(tester, find.text('Confirm'));
      expect(
        find.text('This appointment has changed. Review the refreshed queue.'),
        findsOneWidget,
      );
      await usage.flush();
      final outcomes = batches
          .expand((batch) => batch.events)
          .where(
            (event) => event.action == UsageEventActionEnum.startConsultation,
          )
          .map((event) => event.outcome);
      expect(outcomes, contains(UsageEventOutcomeEnum.conflict));
      expect(outcomes, isNot(contains(UsageEventOutcomeEnum.success)));
      await tester.pumpWidget(const SizedBox.shrink());
      await settle(tester);
    },
  );
}
