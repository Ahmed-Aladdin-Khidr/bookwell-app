import 'native_auth_test.dart' show FakeGateway;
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
import 'package:bookwell/features/availability/data/availability_providers.dart';
import 'package:bookwell/features/directory/data/directory_providers.dart';
import 'package:bookwell/features/appointments/presentation/native_booking_screen.dart';
import 'package:bookwell/features/appointments/presentation/native_appointments_screen.dart';
import 'package:bookwell_sdk/bookwell_sdk.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'native_usage_test.dart' show MemoryUsagePreferences;
import 'native_directory_test.dart' show DirectoryLanguage;

const slotId = '11111111-1111-4111-8111-111111111111', slug = 'clinic-$slotId';

class AppointmentAdapter implements HttpClientAdapter {
  final requests = <RequestOptions>[],
      bookings = <Map<String, dynamic>>[],
      profiles = <Map<String, dynamic>>[];
  bool failFirst = false, holdBooking = false, bookingCancelled = false;
  String status = 'scheduled', cancellationResult = 'cancelled';
  int cancels = 0;
  final profile = <String, dynamic>{
    'id': 1,
    'name': 'Synthetic patient',
    'email': 'synthetic@example.invalid',
    'phone': '+12025550100',
    'language': 'en',
  };
  Map<String, dynamic> get clinic => {
    'clinicId': 7,
    'slug': slug,
    'timezone': 'Africa/Cairo',
    'name': 'Synthetic public clinic',
    'nameAr': 'عيادة تجريبية',
    'location': 'Synthetic city',
    'locationAr': 'مدينة تجريبية',
    'publicPhone': '',
    'publicEmail': 'desk@example.invalid',
  };
  Map<String, dynamic> get slot => {
    'id': slotId,
    'publicName': 'Synthetic clinician',
    'publicNameAr': 'ممارس تجريبي',
    'startsAt': 1800000000000,
    'endsAt': 1800001800000,
    'kind': 'clinic',
  };
  Map<String, dynamic> get appointment => {
    'id': slotId,
    'slotId': slotId,
    'clinic': clinic,
    'practitioner': {
      'publicName': 'Synthetic clinician',
      'publicNameAr': 'ممارس تجريبي',
    },
    'startsAt': 1800000000000,
    'endsAt': 1800001800000,
    'kind': 'clinic',
    'status': status,
    'practitionerAvailable': true,
  };
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? stream,
    Future<void>? cancel,
  ) async {
    requests.add(options);
    Object body;
    var code = 200;
    final route = options.uri.path;
    if (route == '/v1/session') {
      body = {'user': profile, 'clinics': <Object>[]};
    } else if (route == '/v1/directory/$slug') {
      body = {
        'clinicId': 7,
        'slug': slug,
        'timezone': 'Africa/Cairo',
        'profile':
            {
              ...clinic,
              'specialty': 'General medicine',
              'specialtyAr': 'طب عام',
              'description': '',
              'descriptionAr': '',
            }..removeWhere(
              (key, _) => ['clinicId', 'slug', 'timezone'].contains(key),
            ),
      };
    } else if (route == '/v1/directory/$slug/availability/$slotId') {
      body = slot;
    } else if (route == '/v1/me' && options.method == 'PATCH') {
      final input = Map<String, dynamic>.from(
        (options.data is String ? jsonDecode(options.data) : options.data)
            as Map,
      );
      profiles.add(input);
      profile.addAll(input);
      body = profile;
    } else if (route == '/v1/appointments' && options.method == 'POST') {
      bookings.add(
        Map<String, dynamic>.from(
          (options.data is String ? jsonDecode(options.data) : options.data)
              as Map,
        ),
      );
      if (holdBooking) {
        unawaited(cancel?.then((_) => bookingCancelled = true));
        return Completer<ResponseBody>().future;
      }
      code = failFirst && bookings.length == 1 ? 503 : 201;
      body = code == 503
          ? {'code': 'PRIVATE provider failure', 'requestId': 'synthetic'}
          : appointment;
    } else if (route == '/v1/me/appointments') {
      body = {
        'appointments': [appointment],
        'nextAfter': null,
      };
    } else if (route == '/v1/me/appointments/$slotId' &&
        options.method == 'DELETE') {
      cancels++;
      status = cancellationResult;
      body = appointment;
    } else {
      throw StateError('Unexpected synthetic route');
    }
    return ResponseBody.fromString(
      jsonEncode(body),
      code,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  WidgetController.hitTestWarningShouldBeFatal = true;
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
    }
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder target) async {
    FocusManager.instance.primaryFocus?.unfocus();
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
    AppointmentAdapter adapter, {
    bool appointments = false,
    String language = 'en',
    double scale = 1,
    Stream<AuthIdentity?>? identities,
    NativeUsage? usage,
    FakeGateway? gateway,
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
        key: UniqueKey(),
        overrides: [
          authGatewayProvider.overrideWith(
            (ref) async => gateway ?? FakeGateway(),
          ),
          clinicApiProvider('synthetic').overrideWith((ref) => client),
          publicDirectoryApiProvider.overrideWith(
            (ref) => client.getDirectoryApi(),
          ),
          publicAvailabilityApiProvider.overrideWith(
            (ref) => client.getAvailabilityApi(),
          ),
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
          home: appointments
              ? const NativeAppointmentsScreen()
              : const NativeBookingScreen(slug: slug, slotId: slotId),
        ),
      ),
    );
    await settle(tester);
  }

  Finder key(String value) => find.byKey(ValueKey('booking-$value'));
  testWidgets(
    'native review rechecks exact public slot without a bearer and requires fresh sharing consent',
    (tester) async {
      final adapter = AppointmentAdapter()..failFirst = true;
      await mount(tester, adapter);
      final public = adapter.requests
          .where((request) => request.uri.path.startsWith('/v1/directory/'))
          .toList();
      expect(public, hasLength(2));
      expect(
        public.every(
          (request) => !request.headers.containsKey('Authorization'),
        ),
        isTrue,
      );
      await tap(tester, key('submit'));
      expect(adapter.bookings, isEmpty);
      await tap(tester, key('consent'));
      expect(tester.widget<CheckboxListTile>(key('consent')).value, isTrue);
      await tester.scrollUntilVisible(
        key('name'),
        -200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(key('name'));
      final editable = find.descendant(
        of: key('name'),
        matching: find.byType(EditableText),
      );
      await tester.tap(editable);
      await settle(tester);
      expect(tester.widget<EditableText>(editable).focusNode.hasFocus, isTrue);
      await tester.enterText(editable, 'Updated synthetic patient');
      await tester.pump();
      await tester.testTextInput.receiveAction(TextInputAction.done);
      FocusManager.instance.primaryFocus?.unfocus();
      await settle(tester);
      await tap(tester, key('submit'));
      expect(adapter.bookings, isEmpty);
      await tap(tester, key('consent'));
      await tap(tester, key('submit'));
      expect(adapter.bookings, hasLength(1));
      expect(adapter.profiles, hasLength(1));
      expect(find.textContaining('Your details are kept'), findsOneWidget);
      expect(find.textContaining('PRIVATE provider'), findsNothing);
      await tap(tester, key('submit'));
      expect(adapter.bookings, hasLength(2));
      expect(adapter.bookings[0], adapter.bookings[1]);
      expect(adapter.bookings[0].keys.toSet(), {
        'slotId',
        'patientName',
        'patientPhone',
        'confirmClinicAccess',
        'requestId',
      });
      expect(adapter.profiles, hasLength(1));
      expect(find.text('Appointment booked'), findsOneWidget);
    },
  );
  testWidgets(
    'native cancelled replay does not claim a newly booked appointment',
    (tester) async {
      final adapter = AppointmentAdapter()..status = 'cancelled';
      await mount(tester, adapter, language: 'ar', scale: 1.25);
      await tap(tester, key('consent'));
      await tap(tester, key('submit'));
      expect(find.text('تم حجز الموعد'), findsNothing);
      expect(find.textContaining('تم إلغاء هذا الحجز سابقًا'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'native appointment cancellation needs confirmation and keeps history',
    (tester) async {
      final adapter = AppointmentAdapter();
      await mount(tester, adapter, appointments: true);
      await tap(
        tester,
        find.widgetWithText(OutlinedButton, 'Cancel appointment'),
      );
      expect(adapter.cancels, 0);
      await tap(tester, find.text('Keep appointment'));
      expect(adapter.cancels, 0);
      await tap(
        tester,
        find.widgetWithText(OutlinedButton, 'Cancel appointment'),
      );
      await tap(tester, find.text('Yes, cancel appointment'));
      expect(adapter.cancels, 1);
      expect(find.text('Appointment cancelled.'), findsOneWidget);
      expect(find.text('Synthetic public clinic'), findsOneWidget);
      expect(
        find.widgetWithText(OutlinedButton, 'Cancel appointment'),
        findsNothing,
      );
    },
  );
  testWidgets(
    'native unfinished booking cancels its request when the view closes',
    (tester) async {
      final adapter = AppointmentAdapter()..holdBooking = true;
      await mount(tester, adapter);
      await tap(tester, key('consent'));
      await tap(tester, key('submit'));
      expect(adapter.bookings, hasLength(1));
      await tester.pumpWidget(const SizedBox.shrink());
      await settle(tester);
      expect(adapter.bookingCancelled, isTrue);
    },
  );
  testWidgets(
    'native booking action telemetry excludes details and respects opt-out during retry',
    (tester) async {
      final batches = <UsageBatch>[];
      final usage = NativeUsage(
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
      await usage.initialize();
      addTearDown(usage.dispose);
      final adapter = AppointmentAdapter()..failFirst = true;
      await mount(tester, adapter, usage: usage);
      await tap(tester, key('submit'));
      await tap(tester, key('consent'));
      await tap(tester, key('submit'));
      await usage.flush();
      final events = batches.expand((batch) => batch.events).toList();
      expect(
        events.any(
          (event) =>
              event.action == UsageEventActionEnum.bookAppointment &&
              event.outcome == UsageEventOutcomeEnum.validation,
        ),
        isTrue,
      );
      expect(
        events.any(
          (event) =>
              event.action == UsageEventActionEnum.bookAppointment &&
              event.outcome == UsageEventOutcomeEnum.unavailable,
        ),
        isTrue,
      );
      final encoded = jsonEncode(
        events.map((event) => event.toJson()).toList(),
      );
      for (final secret in [
        'Synthetic',
        'synthetic@',
        slotId,
        'Africa/Cairo',
        'synthetic-token',
        'PRIVATE provider',
      ]) {
        expect(encoded, isNot(contains(secret)));
      }
      await usage.setEnabled(false);
      final before = batches.length;
      await tap(tester, key('submit'));
      await usage.flush();
      expect(adapter.bookings, hasLength(2));
      expect(batches.length, before);
    },
  );
  testWidgets(
    'native sign-in returns to the selected appointment without losing the selection',
    (tester) async {
      final gateway = FakeGateway(), adapter = AppointmentAdapter();
      addTearDown(gateway.changes.close);
      await mount(
        tester,
        adapter,
        identities: gateway.identities,
        gateway: gateway,
      );
      expect(
        adapter.requests.where(
          (request) => request.uri.path.startsWith('/v1/directory/'),
        ),
        isEmpty,
      );
      gateway.user = const AuthIdentity(uid: 'synthetic', verified: true);
      gateway.changes.add(gateway.user);
      await settle(tester);
      expect(find.text('Review your appointment'), findsOneWidget);
      expect(
        adapter.requests.any(
          (request) => request.uri.path.endsWith('/availability/$slotId'),
        ),
        isTrue,
      );
      expect(adapter.bookings, isEmpty);
    },
  );
  testWidgets(
    'native changed booking and cancellation responses record conflicts without private event values',
    (tester) async {
      final batches = <UsageBatch>[],
          usage = NativeUsage(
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
      await usage.initialize();
      addTearDown(usage.dispose);
      final replay = AppointmentAdapter()..status = 'cancelled';
      await mount(tester, replay, usage: usage);
      await tap(tester, key('consent'));
      await tap(tester, key('submit'));
      expect(
        find.textContaining('This booking was already cancelled'),
        findsOneWidget,
      );
      final changed = AppointmentAdapter()..cancellationResult = 'completed';
      await mount(tester, changed, appointments: true, usage: usage);
      await tap(
        tester,
        find.widgetWithText(OutlinedButton, 'Cancel appointment'),
      );
      await tap(
        tester,
        find.widgetWithText(TextButton, 'Yes, cancel appointment'),
      );
      expect(find.text('Appointment cancelled.'), findsNothing);
      expect(
        find.textContaining('Your appointment has changed'),
        findsOneWidget,
      );
      await usage.flush();
      final events = batches.expand((batch) => batch.events).toList();
      for (final action in [
        UsageEventActionEnum.bookAppointment,
        UsageEventActionEnum.cancelAppointment,
      ]) {
        expect(
          events.any(
            (event) =>
                event.action == action &&
                event.outcome == UsageEventOutcomeEnum.conflict,
          ),
          isTrue,
        );
        expect(
          events.any(
            (event) =>
                event.action == action &&
                event.event == UsageEventEventEnum.actionSuccess,
          ),
          isFalse,
        );
      }
      final encoded = jsonEncode(
        events.map((event) => event.toJson()).toList(),
      );
      for (final value in [
        'Synthetic',
        'synthetic@',
        slotId,
        slug,
        'synthetic-token',
      ]) {
        expect(encoded, isNot(contains(value)));
      }
    },
  );
}
