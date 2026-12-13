import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:bookwell/core/analytics/native_usage.dart';
import 'package:bookwell/core/analytics/native_usage_provider.dart';
import 'native_usage_test.dart' show MemoryUsagePreferences;
import 'package:bookwell/core/branding/bookwell_brand.dart';
import 'package:bookwell/core/i18n/app_language.dart';
import 'package:bookwell/core/network/api_providers.dart';
import 'package:bookwell/core/network/clinic_client.dart';
import 'package:bookwell/features/auth/data/auth_gateway.dart';
import 'package:bookwell/features/auth/data/auth_providers.dart';
import 'package:bookwell/features/availability/presentation/native_availability_screen.dart';
import 'package:bookwell/features/availability/presentation/native_slot_editor.dart';
import 'package:bookwell/features/availability/data/clinic_time.dart';
import 'package:bookwell/features/availability/data/availability_providers.dart';
import 'native_publication_test.dart' show publicProfile;
import 'package:bookwell_sdk/bookwell_sdk.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'native_directory_test.dart' show DirectoryLanguage;

class AvailabilityAdapter implements HttpClientAdapter {
  final requests = <RequestOptions>[];
  final writes = <Map<String, dynamic>>[];
  bool failSave = false,
      publicGone = false,
      holdPublic = false,
      publicCancelled = false;
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? stream,
    Future<void>? cancel,
  ) async {
    requests.add(options);
    Object result = {'members': <Object>[], 'nextAfter': null};
    var status = 200;
    if (options.uri.path.endsWith('/availability')) {
      if (holdPublic) {
        unawaited(cancel?.then((_) => publicCancelled = true));
        return Completer<ResponseBody>().future;
      }
      if (publicGone) {
        status = 404;
        result = {'code': 'not_found', 'requestId': 'synthetic'};
      } else {
        result = {
          'slots': [
            {
              'id': '11111111-1111-4111-8111-111111111111',
              'publicName': 'Published synthetic clinician',
              'publicNameAr': '',
              'startsAt': DateTime.now()
                  .add(const Duration(days: 2))
                  .millisecondsSinceEpoch,
              'endsAt': DateTime.now()
                  .add(const Duration(days: 2, minutes: 30))
                  .millisecondsSinceEpoch,
              'kind': 'clinic',
            },
          ],
          'nextAfter': 'synthetic-next-page',
        };
      }
    } else if (options.method == 'POST') {
      final input = Map<String, dynamic>.from(
        (options.data is String ? jsonDecode(options.data) : options.data)
            as Map,
      );
      writes.add(input);
      status = failSave ? 503 : 201;
      result = failSave
          ? {'code': 'private-provider-message', 'requestId': 'synthetic'}
          : {
              'id': '11111111-1111-4111-8111-111111111111',
              'practitionerId': input['practitionerId'],
              'publicName': input['publicName'],
              'publicNameAr': input['publicNameAr'],
              'startsAt': input['startsAt'],
              'endsAt':
                  (input['startsAt'] as int) +
                  (input['durationMinutes'] as int) * 60000,
              'kind': input['kind'],
              'status': 'open',
            };
    } else if (options.uri.path.endsWith('/slots')) {
      result = {'slots': <Object>[], 'nextAfter': null};
    }
    return ResponseBody.fromString(
      jsonEncode(result),
      status,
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
  ClinicMembership clinic({String role = 'practitioner', bool owner = true}) =>
      ClinicMembership.fromJson({
        'clinicId': 7,
        'name': 'Private synthetic clinic',
        'slug': 'clinic-11111111-1111-4111-8111-111111111111',
        'timezone': 'Africa/Cairo',
        'role': role,
        'isOwner': owner,
      });
  Future<void> settle(WidgetTester tester) async {
    await tester.pumpAndSettle();
    for (
      var i = 0;
      i < 60 && find.byType(CircularProgressIndicator).evaluate().isNotEmpty;
      i++
    ) {
      await tester.pump(const Duration(milliseconds: 100));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
    }
    await tester.pumpAndSettle();
  }

  Future<void> mount(
    WidgetTester tester,
    AvailabilityAdapter adapter, {
    String role = 'practitioner',
    bool owner = true,
    String language = 'en',
    double scale = 1,
    bool editor = true,
    Stream<AuthIdentity?>? identities,
    NativeUsage? usage,
  }) async {
    final client = createClinicClient(
      () async => 'synthetic-token',
      transport: Dio()..httpClientAdapter = adapter,
    );
    final membership = clinic(role: role, owner: owner);
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          clinicApiProvider('synthetic').overrideWith((ref) => client),
          if (usage != null)
            nativeUsageProvider.overrideWith((ref) async => usage),
          authIdentityProvider.overrideWith(
            (ref) =>
                identities ??
                Stream.value(
                  const AuthIdentity(uid: 'synthetic', verified: true),
                ),
          ),
          appLanguageProvider.overrideWith(() => DirectoryLanguage(language)),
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
          home: editor
              ? NativeSlotEditor(
                  uid: 'synthetic',
                  clinic: membership,
                  accountId: 1,
                )
              : NativeAvailabilityScreen(
                  uid: 'synthetic',
                  clinic: membership,
                  accountId: 1,
                ),
        ),
      ),
    );
    await settle(tester);
  }

  Finder field(String name) => find.byKey(ValueKey('slot-$name'));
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

  Future<void> fill(WidgetTester tester, String name, String value) async {
    if (field(name).evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        field(name),
        -200,
        scrollable: find.byType(Scrollable).first,
      );
    }
    await tester.ensureVisible(field(name));
    final editable = find.descendant(
      of: field(name),
      matching: find.byType(EditableText),
    );
    await tester.ensureVisible(editable);
    await tester.tap(editable);
    await settle(tester);
    expect(tester.widget<EditableText>(editable).focusNode.hasFocus, isTrue);
    await tester.enterText(editable, value);
    await tester.pump();
    expect(tester.widget<TextFormField>(field(name)).controller!.text, value);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    FocusManager.instance.primaryFocus?.unfocus();
    await settle(tester);
  }

  Future<void> chooseTime(WidgetTester tester) async {
    await tap(tester, field('date'));
    expect(find.byType(DatePickerDialog), findsOneWidget);
    await tap(tester, find.text('OK'));
    await tap(tester, field('time'));
    expect(find.byType(TimePickerDialog), findsOneWidget);
    await tap(tester, find.text('OK'));
  }

  Future<void> mountPublic(
    WidgetTester tester,
    AvailabilityAdapter adapter,
  ) async {
    var tokenReads = 0;
    final client = createClinicClient(() async {
      tokenReads++;
      throw StateError('Public route requested auth');
    }, transport: Dio()..httpClientAdapter = adapter);
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          publicAvailabilityApiProvider.overrideWith(
            (ref) => client.getAvailabilityApi(),
          ),
          authIdentityProvider.overrideWith(
            (ref) => throw StateError('Public route read Firebase identity'),
          ),
          appLanguageProvider.overrideWith(() => DirectoryLanguage('en')),
        ],
        child: MaterialApp(
          theme: bookwellTheme(),
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: NativePublicAvailabilityScreen(
            clinic: PublicClinic.fromJson({
              'clinicId': 7,
              'slug': 'clinic-11111111-1111-4111-8111-111111111111',
              'timezone': 'Africa/Cairo',
              'profile': publicProfile(),
            }),
          ),
        ),
      ),
    );
    await settle(tester);
    expect(tokenReads, 0);
  }

  testWidgets(
    'public times require neither Firebase identity nor bearer tokens and clear after withdrawal',
    (tester) async {
      final adapter = AvailabilityAdapter();
      await mountPublic(tester, adapter);
      expect(find.text('Published synthetic clinician'), findsOneWidget);
      expect(
        adapter.requests.single.headers.keys.map((key) => key.toLowerCase()),
        isNot(contains('authorization')),
      );
      adapter.publicGone = true;
      await tap(tester, find.widgetWithText(OutlinedButton, 'Show more times'));
      expect(find.text('Published synthetic clinician'), findsNothing);
      expect(
        find.text('Appointment times could not be loaded. Please try again.'),
        findsOneWidget,
      );
      expect(
        adapter.requests.last.queryParameters['after'],
        'synthetic-next-page',
      );
    },
  );
  testWidgets(
    'disposing a public availability page cancels its pending request',
    (tester) async {
      final adapter = AvailabilityAdapter()..holdPublic = true;
      // The loading spinner deliberately remains, so do not wait for settle here.
      final client = createClinicClient(
        () async => null,
        transport: Dio()..httpClientAdapter = adapter,
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            publicAvailabilityApiProvider.overrideWith(
              (ref) => client.getAvailabilityApi(),
            ),
          ],
          child: MaterialApp(
            home: NativePublicAvailabilityScreen(
              clinic: PublicClinic.fromJson({
                'clinicId': 7,
                'slug': 'clinic-11111111-1111-4111-8111-111111111111',
                'timezone': 'Africa/Cairo',
                'profile': publicProfile(),
              }),
            ),
          ),
        ),
      );
      for (
        var attempt = 0;
        attempt < 30 && adapter.requests.isEmpty;
        attempt++
      ) {
        await tester.pump(const Duration(milliseconds: 20));
      }
      expect(tester.takeException(), isNull);
      expect(adapter.requests, hasLength(1));
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      expect(adapter.publicCancelled, isTrue);
    },
  );
  testWidgets(
    'availability outcomes exclude entered details and opt-out stops actual form events',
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
      final adapter = AvailabilityAdapter()..failSave = true;
      await mount(tester, adapter, usage: usage);
      await fill(tester, 'public-name', 'PRIVATE INPUT EXCLUDED');
      await chooseTime(tester);
      await tap(tester, field('consent'));
      await tap(tester, field('submit'));
      await usage.flush();
      final events = batches.expand((batch) => batch.events).toList();
      expect(
        events.any(
          (e) =>
              e.screen == UsageEventScreenEnum.clinicAvailability &&
              e.action == UsageEventActionEnum.createSlot &&
              e.event == UsageEventEventEnum.actionAttempt,
        ),
        isTrue,
      );
      expect(
        events.any(
          (e) =>
              e.action == UsageEventActionEnum.createSlot &&
              e.event == UsageEventEventEnum.actionFailure,
        ),
        isTrue,
      );
      final encoded = jsonEncode(events.map((e) => e.toJson()).toList());
      for (final secret in [
        'PRIVATE INPUT',
        'Africa/Cairo',
        'synthetic-token',
        'private-provider-message',
      ]) {
        expect(encoded, isNot(contains(secret)));
      }
      expect(
        events.every(
          (e) =>
              e.mode == UsageEventModeEnum.native_ &&
              e.platform == usage.platform,
        ),
        isTrue,
      );
      await tap(tester, find.byTooltip('Usage privacy'));
      await tap(tester, find.byType(SwitchListTile));
      expect(usage.enabled, isFalse);
      await tap(tester, find.widgetWithText(FilledButton, 'Done'));
      final before = batches.length;
      await tap(tester, field('submit'));
      await usage.flush();
      expect(adapter.writes, hasLength(2));
      expect(batches.length, before);
    },
  );
  testWidgets(
    'native pickers, consent reset and uncertain-save retry keep one request identity',
    (tester) async {
      final adapter = AvailabilityAdapter()..failSave = true;
      await mount(tester, adapter);
      expect(
        tester.widget<TextFormField>(field('public-name')).controller!.text,
        isEmpty,
      );
      await fill(tester, 'public-name', 'Synthetic public clinician');
      await chooseTime(tester);
      await tap(tester, field('consent'));
      expect(tester.widget<CheckboxListTile>(field('consent')).value, isTrue);
      await fill(tester, 'public-name', 'Synthetic edited public clinician');
      expect(tester.widget<CheckboxListTile>(field('consent')).value, isFalse);
      await tap(tester, field('consent'));
      await tap(tester, field('submit'));
      expect(adapter.writes, hasLength(1));
      expect(find.textContaining('Your details are kept'), findsOneWidget);
      expect(find.text('private-provider-message'), findsNothing);
      await tap(tester, field('submit'));
      expect(adapter.writes, hasLength(2));
      expect(adapter.writes[0]['requestId'], adapter.writes[1]['requestId']);
      expect(adapter.writes[0]['confirmPublic'], isTrue);
      expect(adapter.writes[0]['practitionerId'], 1);
      final stamp = adapter.writes[0]['startsAt'] as int;
      expect(clinicInstant(stamp, 'Africa/Cairo').hour, 9);
      expect(adapter.writes[0].keys.toSet(), {
        'practitionerId',
        'publicName',
        'publicNameAr',
        'startsAt',
        'durationMinutes',
        'kind',
        'confirmPublic',
        'requestId',
      });
    },
  );
  testWidgets('receptionists can read times but cannot open the create form', (
    tester,
  ) async {
    final adapter = AvailabilityAdapter();
    await mount(
      tester,
      adapter,
      role: 'receptionist',
      owner: false,
      editor: false,
    );
    expect(
      adapter.requests.where((r) => r.uri.path.endsWith('/slots')),
      hasLength(1),
    );
    expect(find.text('Add time'), findsNothing);
    await mount(tester, adapter, role: 'receptionist', owner: false);
    expect(find.byType(TextFormField), findsNothing);
    expect(find.text('Sign in again to manage clinic times.'), findsOneWidget);
    expect(adapter.writes, isEmpty);
  });
  testWidgets('patient role never fetches private availability', (
    tester,
  ) async {
    final adapter = AvailabilityAdapter();
    await mount(tester, adapter, role: 'patient', owner: false, editor: false);
    // A signed-in patient may bootstrap their own account and inbox, never
    // private clinic availability. Keep unexpected endpoints visible here.
    expect(
      adapter.requests.where(
        (request) =>
            !request.uri.path.endsWith('/me/notifications') &&
            !request.uri.path.endsWith('/session'),
      ),
      isEmpty,
    );
    expect(find.byType(TextFormField), findsNothing);
  });
  testWidgets('identity change removes unsaved publication details', (
    tester,
  ) async {
    final identities = StreamController<AuthIdentity?>();
    addTearDown(identities.close);
    final adapter = AvailabilityAdapter();
    await mount(tester, adapter, identities: identities.stream);
    identities.add(const AuthIdentity(uid: 'synthetic', verified: true));
    await settle(tester);
    await fill(tester, 'public-name', 'Unsaved private test');
    identities.add(const AuthIdentity(uid: 'different', verified: true));
    await settle(tester);
    expect(find.byType(TextFormField), findsNothing);
    expect(find.text('Unsaved private test'), findsNothing);
    expect(adapter.writes, isEmpty);
  });
  testWidgets(
    'Arabic enlarged text keeps the native editor and privacy controls usable',
    (tester) async {
      final density = tester.view.devicePixelRatio;
      tester.view.physicalSize = Size(320 * density, 900 * density);
      addTearDown(tester.view.resetPhysicalSize);
      await mount(tester, AvailabilityAdapter(), language: 'ar', scale: 1.3);
      expect(find.text('إضافة وقت موعد'), findsOneWidget);
      await fill(tester, 'public-name', 'ممارس تجريبي');
      await tap(tester, field('consent'));
      expect(tester.widget<CheckboxListTile>(field('consent')).value, isTrue);
      expect(tester.takeException(), isNull);
    },
  );
}
