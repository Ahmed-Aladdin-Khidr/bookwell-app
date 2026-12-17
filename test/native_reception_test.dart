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
import 'package:bookwell/features/reception/presentation/native_reception_screen.dart';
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

class ReceptionAdapter extends AppointmentAdapter {
  int confirms = 0, scheduleReads = 0;
  bool failFirstConfirmation = false,
      denyMore = false,
      includeSecond = false,
      onlyAssigned = false,
      hold = false,
      cancelled = false;
  int? checked;
  final staffWrites = <Map<String, dynamic>>[];
  Map<String, dynamic> staff({bool second = false}) => {
    'appointment': {
      ...appointment,
      'id': second ? '22222222-2222-4222-8222-222222222222' : appointment['id'],
      'startsAt': DateTime.now().millisecondsSinceEpoch,
      'endsAt': DateTime.now()
          .add(const Duration(minutes: 30))
          .millisecondsSinceEpoch,
      'arrivalRequestedAt': DateTime.now().millisecondsSinceEpoch,
      'checkedInAt': checked,
    },
    'patient': {
      'name': second ? 'PRIVATE second patient' : 'PRIVATE synthetic patient',
      'email': 'patient@example.invalid',
      'phone': '+20123456789',
    },
  };
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? stream,
    Future<void>? cancel,
  ) async {
    final path = options.uri.path;
    if (path != '/v1/clinics/7/appointments' && !path.endsWith('/check-in')) {
      return super.fetch(options, stream, cancel);
    }
    requests.add(options);
    // Live transport callbacks can finish during a guarded UI pump. Flutter
    // documents expectSync for this case; ordinary expect creates a Dio error.
    expectSync(options.headers['Authorization'], 'Bearer synthetic-token');
    Object body;
    var code = 200;
    if (options.method == 'GET') {
      scheduleReads++;
      expectSync(
        options.queryParameters.keys.every(
          (key) => ['from', 'until', 'limit', 'after'].contains(key),
        ),
        isTrue,
      );
      final after = options.queryParameters['after'];
      if (denyMore && after != null) {
        code = 403;
        body = {'code': 'staff_required', 'requestId': 'synthetic'};
      } else {
        body = {
          'appointments': [
            staff(),
            if (includeSecond && !onlyAssigned) staff(second: true),
          ],
          'nextAfter': denyMore ? 'synthetic-cursor' : null,
        };
      }
    } else {
      confirms++;
      final input = Map<String, dynamic>.from(
        (options.data is String ? jsonDecode(options.data) : options.data)
            as Map,
      );
      staffWrites.add(input);
      expectSync(input, {'confirmPresent': true,'patientPhone':'+20123456789'});
      if (hold) {
        unawaited(cancel?.then((_) => cancelled = true));
        return Completer<ResponseBody>().future;
      }
      code = failFirstConfirmation && confirms == 1 ? 503 : 200;
      if (code == 200) {
        status = 'checked_in';
        checked ??= DateTime.now().millisecondsSinceEpoch;
      }
      body = code == 503
          ? {'code': 'PRIVATE provider error', 'requestId': 'synthetic'}
          : staff();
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

ClinicMembership receptionClinic({
  String role = 'receptionist',
  bool owner = false,
}) => ClinicMembership.fromJson({
  'clinicId': 7,
  'name': 'PRIVATE clinic workspace',
  'slug': 'clinic-11111111-1111-4111-8111-111111111111',
  'timezone': 'Africa/Cairo',
  'role': role,
  'isOwner': owner,
});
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
    ReceptionAdapter adapter, {
    String language = 'en',
    double scale = 1,
    String role = 'receptionist',
    ValueNotifier<ClinicMembership>? membership,
    NativeUsage? usage,
  }) async {
    final client = createClinicClient(
          () async => 'synthetic-token',
          transport: Dio()..httpClientAdapter = adapter,
        ),
        value = membership ?? ValueNotifier(receptionClinic(role: role));
    if (membership == null) addTearDown(value.dispose);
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
          home: ValueListenableBuilder(
            valueListenable: value,
            builder: (context, clinic, child) =>
                NativeReceptionScreen(uid: 'synthetic', clinic: clinic),
          ),
        ),
      ),
    );
    await settle(tester);
  }

  Finder open() => find.widgetWithText(FilledButton, 'Check in patient');
  Finder confirm() => find.widgetWithText(TextButton, 'Confirm check-in');
  testWidgets(
    'native reception requires deliberate presence and can retry a failed confirmation',
    (tester) async {
      final adapter = ReceptionAdapter()..failFirstConfirmation = true;
      await mount(tester, adapter);
      await tap(tester, open());
      await tap(tester, confirm());
      expect(adapter.confirms, 0);
      expect(
        find.text('Enter the matching patient phone and verify physical presence.'),
        findsOneWidget,
      );
      await tester.enterText(find.byKey(const Key('reception-contact-phone')), '+٢٠١٢٣٤٥٦٧٨٩');
      tester.testTextInput.hide();
      await tester.pumpAndSettle();
      await tap(tester, find.byKey(const ValueKey('reception-presence')));
      await tap(tester, confirm());
      expect(adapter.confirms, 1);
      expect(find.textContaining('Check-in could not'), findsOneWidget);
      expect(find.text('PRIVATE provider error'), findsNothing);
      await tap(tester, open());
      await tester.enterText(find.byKey(const Key('reception-contact-phone')), '+٢٠١٢٣٤٥٦٧٨٩');
      tester.testTextInput.hide();
      await tester.pumpAndSettle();
      await tap(tester, find.byKey(const ValueKey('reception-presence')));
      await tap(tester, confirm());
      expect(adapter.confirms, 2);
      expect(find.text('Patient checked in.'), findsOneWidget);
      expect(find.text('Checked in'), findsOneWidget);
      expect(
        adapter.staffWrites.every(
          (input) => input.length == 2 && input['confirmPresent'] == true && input['patientPhone']=='+20123456789',
        ),
        isTrue,
      );
    },
  );
  testWidgets(
    'native practitioners have read-only assigned appointments and patient roles cannot load staff contacts',
    (tester) async {
      final adapter = ReceptionAdapter();
      await mount(tester, adapter, role: 'practitioner');
      expect(find.text('PRIVATE synthetic patient'), findsOneWidget);
      expect(open(), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
      await settle(tester);
      final patient = ReceptionAdapter();
      await mount(tester, patient, role: 'patient');
      expect(patient.scheduleReads, 0);
      expect(find.text('patient@example.invalid'), findsNothing);
    },
  );
  testWidgets(
    'native pagination authorization loss clears private patient contacts',
    (tester) async {
      final adapter = ReceptionAdapter()..denyMore = true;
      await mount(tester, adapter);
      expect(find.text('patient@example.invalid'), findsOneWidget);
      await tap(
        tester,
        find.widgetWithText(OutlinedButton, 'Show more appointments'),
      );
      expect(
        find.textContaining('Your clinic access has changed'),
        findsOneWidget,
      );
      expect(find.text('patient@example.invalid'), findsNothing);
      expect(find.text('PRIVATE synthetic patient'), findsNothing);
    },
  );
  testWidgets(
    'native role cache changes refetch instead of reusing a broader private schedule',
    (tester) async {
      final adapter = ReceptionAdapter()..includeSecond = true;
      final membership = ValueNotifier(receptionClinic(owner: true));
      addTearDown(membership.dispose);
      await mount(tester, adapter, membership: membership);
      await tester.scrollUntilVisible(
        find.text('PRIVATE second patient'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('PRIVATE second patient'), findsOneWidget);
      adapter.onlyAssigned = true;
      membership.value = receptionClinic(role: 'practitioner');
      await tester.pump();
      expect(find.text('PRIVATE second patient'), findsNothing);
      await settle(tester);
      // Integration runtimes may still be completing the newly scoped async read
      // after animation settling. Await its observable result with a strict bound.
      for (var i = 0; i < 40 && adapter.scheduleReads < 2; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 25)),
        );
      }
      expect(
        adapter.scheduleReads,
        2,
        reason:
            'role=${tester.widget<NativeReceptionScreen>(find.byType(NativeReceptionScreen)).clinic.role.name}; denied=${find.textContaining("Sign in again or check").evaluate().length}; loadError=${find.textContaining("Appointments could not be loaded").evaluate().length}; requestPaths=${adapter.requests.map((request) => '${request.method}:${request.uri.path}').toList()}; confirms=${adapter.confirms}',
      );
      await settle(tester);
      expect(find.text('PRIVATE synthetic patient'), findsOneWidget);
      expect(find.text('PRIVATE second patient'), findsNothing);
      expect(open(), findsNothing);
    },
  );
  testWidgets(
    'native Arabic reception supports enlarged320px text and the platform date picker',
    (tester) async {
      final ratio = tester.view.devicePixelRatio;
      tester.view.physicalSize = Size(320 * ratio, 850 * ratio);
      addTearDown(tester.view.resetPhysicalSize);
      final adapter = ReceptionAdapter();
      await mount(tester, adapter, language: 'ar', scale: 1.25);
      await tap(tester, find.byKey(const ValueKey('reception-day')));
      expect(find.byType(DatePickerDialog), findsOneWidget);
      final label = MaterialLocalizations.of(
        tester.element(find.byType(DatePickerDialog)),
      ).okButtonLabel;
      await tap(tester, find.widgetWithText(TextButton, label));
      await tap(tester, find.widgetWithText(FilledButton, 'تسجيل وصول المريض'));
      await tester.enterText(find.byKey(const Key('reception-contact-phone')), '+٢٠١٢٣٤٥٦٧٨٩');
      tester.testTextInput.hide();
      await tester.pumpAndSettle();
      await tap(tester, find.byKey(const ValueKey('reception-presence')));
      await tap(tester, find.widgetWithText(TextButton, 'تأكيد تسجيل الوصول'));
      expect(find.text('تم تسجيل وصول المريض.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('native reception disposal aborts an outstanding check-in', (
    tester,
  ) async {
    final adapter = ReceptionAdapter()..hold = true;
    await mount(tester, adapter);
    await tap(tester, open());
    await tester.enterText(find.byKey(const Key('reception-contact-phone')), '+٢٠١٢٣٤٥٦٧٨٩');
      tester.testTextInput.hide();
      await tester.pumpAndSettle();
      await tap(tester, find.byKey(const ValueKey('reception-presence')));
    await tester.tap(confirm());
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
    }
    expect(adapter.confirms, 1);
    await tester.pumpWidget(const SizedBox.shrink());
    await settle(tester);
    expect(adapter.cancelled, isTrue);
  });
  testWidgets(
    'native reception analytics exclude contacts and opt-out stops actual confirmation outcomes',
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
      final adapter = ReceptionAdapter()..failFirstConfirmation = true;
      await mount(tester, adapter, usage: service);
      await tap(tester, open());
      await tap(tester, confirm());
      await tester.enterText(find.byKey(const Key('reception-contact-phone')), '+٢٠١٢٣٤٥٦٧٨٩');
      tester.testTextInput.hide();
      await tester.pumpAndSettle();
      await tap(tester, find.byKey(const ValueKey('reception-presence')));
      await tap(tester, confirm());
      await service.flush();
      final events = batches.expand((batch) => batch.events).toList();
      expect(
        events.any(
          (event) =>
              event.action == UsageEventActionEnum.confirmArrival &&
              event.outcome == UsageEventOutcomeEnum.validation,
        ),
        isTrue,
      );
      expect(
        events.any(
          (event) =>
              event.action == UsageEventActionEnum.confirmArrival &&
              event.outcome == UsageEventOutcomeEnum.unavailable,
        ),
        isTrue,
      );
      final encoded = jsonEncode(
        events.map((event) => event.toJson()).toList(),
      );
      for (final secret in [
        'PRIVATE',
        'patient@',
        'Africa/Cairo',
        'synthetic-token',
        '+201234',
      ]) {
        expect(encoded, isNot(contains(secret)));
      }
      await service.setEnabled(false);
      final before = batches.length;
      await tap(tester, open());
      await tester.enterText(find.byKey(const Key('reception-contact-phone')), '+٢٠١٢٣٤٥٦٧٨٩');
      tester.testTextInput.hide();
      await tester.pumpAndSettle();
      await tap(tester, find.byKey(const ValueKey('reception-presence')));
      await tap(tester, confirm());
      await service.flush();
      expect(adapter.confirms, 2);
      expect(batches.length, before);
    },
  );
}
