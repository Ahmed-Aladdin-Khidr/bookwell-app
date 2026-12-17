import 'package:bookwell/core/analytics/native_usage.dart';
import 'package:bookwell/core/analytics/native_usage_provider.dart';
import 'package:bookwell_sdk/bookwell_sdk.dart';
import 'package:flutter/foundation.dart';
import 'native_usage_test.dart' show MemoryUsagePreferences;
import 'dart:async';
import 'dart:convert';
import 'package:bookwell/core/branding/bookwell_brand.dart';
import 'package:bookwell/core/i18n/app_language.dart';
import 'package:bookwell/core/network/api_providers.dart';
import 'package:bookwell/core/network/clinic_client.dart';
import 'package:bookwell/features/auth/data/auth_gateway.dart';
import 'package:bookwell/features/auth/data/auth_providers.dart';
import 'package:bookwell/features/directory/presentation/native_publication_screen.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'native_directory_test.dart' show DirectoryLanguage;

Map<String, dynamic> publicProfile() => {
  'name': 'Synthetic public clinic',
  'nameAr': '',
  'specialty': 'General medicine',
  'specialtyAr': '',
  'location': 'Synthetic city',
  'locationAr': '',
  'description': '',
  'descriptionAr': '',
  'publicPhone': '',
  'publicEmail': '',
};

class PublicationAdapter implements HttpClientAdapter {
  bool published = false,
      failLoad = false,
      failSave = false,
      hold = false,
      cancelled = false;
  Map<String, dynamic>? profile;
  final requests = <RequestOptions>[];
  final writes = <Map<String, dynamic>>[];
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? stream,
    Future<void>? cancel,
  ) async {
    requests.add(options);
    var status = 200;
    if (options.method == 'PATCH') {
      final input = Map<String, dynamic>.from(
        (options.data is String ? jsonDecode(options.data) : options.data)
            as Map,
      );
      writes.add(input);
      if (hold) {
        unawaited(cancel?.then((_) => cancelled = true));
        return Completer<ResponseBody>().future;
      }
      if (failSave) {
        status = 503;
      } else {
        published = input['published'] as bool;
        if (input['profile'] != null) {
          profile = Map<String, dynamic>.from(input['profile'] as Map);
        }
      }
    } else if (failLoad) {
      status = 503;
    }
    return ResponseBody.fromString(
      jsonEncode(
        status == 200
            ? {'published': published, if (profile != null) 'profile': profile}
            : {'code': 'private-provider-detail', 'requestId': 'synthetic'},
      ),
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
  Future<void> settle(WidgetTester tester) async {
    await tester.pumpAndSettle();
    for (
      var n = 0;
      n < 60 && find.byType(CircularProgressIndicator).evaluate().isNotEmpty;
      n++
    ) {
      await tester.pump(const Duration(milliseconds: 100));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    await tester.pumpAndSettle();
  }

  Future<void> mount(
    WidgetTester tester,
    PublicationAdapter adapter, {
    String language = 'en',
    double scale = 1,
    Stream<AuthIdentity?>? identities,
    NativeUsage? usage,
  }) async {
    final client = createClinicClient(
      () async => 'synthetic-token',
      transport: Dio()..httpClientAdapter = adapter,
    );
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          if (usage != null)
            nativeUsageProvider.overrideWith((ref) async => usage),
          clinicApiProvider('synthetic').overrideWith((ref) => client),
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
          home: const NativePublicationScreen(
            uid: 'synthetic',
            clinicId: 7,
            slug: 'clinic-11111111-1111-4111-8111-111111111111',
          ),
        ),
      ),
    );
    await settle(tester);
  }

  Finder field(String name) => find.byKey(ValueKey('public-$name'));
  Future<void> fill(WidgetTester tester, String key, String value) async {
    await tester.ensureVisible(field(key));
    await tester.tap(field(key));
    await tester.enterText(field(key), value);
    expect(tester.widget<TextFormField>(field(key)).controller!.text, value);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder target) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    // Real Android keyboard insets can settle after the framework has no scheduled frame.
    // Wait for an actual hittable target; never suppress hit-test misses.
    for (var n = 0; n < 40 && target.hitTestable().evaluate().isEmpty; n++) {
      await tester.pump(const Duration(milliseconds: 100));
      await Future<void>.delayed(const Duration(milliseconds: 25));
      await tester.ensureVisible(target);
    }
    expect(target.hitTestable(), findsOneWidget);
    await tester.tap(target);
    await settle(tester);
  }

  Future<void> required(WidgetTester tester) async {
    await fill(tester, 'name', 'Synthetic public clinic');
    await fill(tester, 'specialty', 'General medicine');
    await fill(tester, 'location', 'Synthetic city');
  }

  testWidgets(
    'native publication metrics exclude entered values and honor privacy switch',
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
      final adapter = PublicationAdapter()..profile = publicProfile();
      await mount(tester, adapter, usage: usage);
      await fill(tester, 'name', 'PRIVATE INPUT NEVER TELEMETRY');
      await tap(tester, find.widgetWithText(OutlinedButton, 'Save privately'));
      await usage.flush();
      final events = batches.expand((batch) => batch.events).toList();
      expect(
        events.any(
          (event) =>
              event.action == UsageEventActionEnum.savePrivateProfile &&
              event.event == UsageEventEventEnum.actionAttempt,
        ),
        isTrue,
      );
      expect(
        events.any(
          (event) =>
              event.action == UsageEventActionEnum.savePrivateProfile &&
              event.event == UsageEventEventEnum.actionSuccess,
        ),
        isTrue,
      );
      expect(
        jsonEncode(events.map((event) => event.toJson()).toList()),
        isNot(contains('PRIVATE INPUT')),
      );
      expect(
        events.every((event) => event.mode == UsageEventModeEnum.native_),
        isTrue,
      );
      expect(events.every((event) => event.platform == usage.platform), isTrue);
      await tap(tester, find.byTooltip('Usage privacy'));
      await tap(tester, find.byType(SwitchListTile));
      expect(usage.enabled, isFalse);
      await tap(tester, find.widgetWithText(FilledButton, 'Done'));
      final previous = batches.length;
      await fill(tester, 'name', 'SECOND PRIVATE INPUT');
      await tap(tester, find.widgetWithText(OutlinedButton, 'Save privately'));
      await usage.flush();
      expect(adapter.writes.length, 2);
      expect(batches.length, previous);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'native publication starts empty and requires fresh consent after every edit',
    (tester) async {
      final adapter = PublicationAdapter();
      await mount(tester, adapter);
      expect(
        tester.widget<TextFormField>(field('name')).controller!.text,
        isEmpty,
      );
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Publish profile'),
            )
            .onPressed,
        isNull,
      );
      await required(tester);
      await tap(tester, find.byType(CheckboxListTile));
      await fill(tester, 'name', 'Edited synthetic clinic');
      expect(
        tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value,
        isFalse,
      );
      await tap(tester, find.byType(CheckboxListTile));
      await tap(tester, find.widgetWithText(FilledButton, 'Publish profile'));
      expect(adapter.writes.single, {
        'published': true,
        'confirmPublic': true,
        'profile': {
          ...publicProfile(),
          'name': 'Edited synthetic clinic',
          'additionalPublicPhones': <String>[],
        },
      });
      expect(find.text('Public profile saved.'), findsOneWidget);
      expect(
        adapter.requests.every(
          (r) =>
              r.headers['Authorization'] == 'Bearer synthetic-token' &&
              r.uri.host == 'api.bookwell.aladdinpop.com' &&
              !r.followRedirects,
        ),
        isTrue,
      );
    },
  );
  testWidgets(
    'native private draft saves without consent and normalizes Arabic/Persian phone digits',
    (tester) async {
      final adapter = PublicationAdapter()..profile = publicProfile();
      await mount(tester, adapter);
      await fill(tester, 'publicPhone', '+٢٠ ۱۲۳');
      await tap(tester, find.widgetWithText(OutlinedButton, 'Save privately'));
      expect(adapter.writes.single, {
        'published': false,
        'profile': {
          ...publicProfile(),
          'publicPhone': '+20 123',
          'additionalPublicPhones': <String>[],
        },
      });
      expect(find.text('Profile saved privately.'), findsOneWidget);
    },
  );
  testWidgets(
    'native withdrawal requires confirmation and never sends unsaved profile edits',
    (tester) async {
      final adapter = PublicationAdapter()
        ..profile = publicProfile()
        ..published = true;
      await mount(tester, adapter);
      await fill(tester, 'name', 'Unsaved local edit');
      await tap(tester, find.widgetWithText(TextButton, 'Withdraw listing'));
      expect(adapter.writes, isEmpty);
      await tap(tester, find.widgetWithText(TextButton, 'Cancel'));
      expect(adapter.writes, isEmpty);
      await tap(tester, find.widgetWithText(TextButton, 'Withdraw listing'));
      await tap(
        tester,
        find.widgetWithText(FilledButton, 'Confirm withdrawal'),
      );
      expect(adapter.writes.single, {'published': false});
      expect(adapter.profile!['name'], 'Synthetic public clinic');
      expect(
        tester.widget<TextFormField>(field('name')).controller!.text,
        'Unsaved local edit',
      );
      expect(
        find.text('Listing withdrawn. Your saved profile is private.'),
        findsOneWidget,
      );
    },
  );
  testWidgets(
    'native publication errors are safe and preserve the draft for explicit retry',
    (tester) async {
      final adapter = PublicationAdapter()
        ..profile = publicProfile()
        ..failSave = true;
      await mount(tester, adapter);
      await fill(tester, 'name', 'Keep this draft');
      await tap(tester, find.widgetWithText(OutlinedButton, 'Save privately'));
      expect(find.text('private-provider-detail'), findsNothing);
      expect(
        tester.widget<TextFormField>(field('name')).controller!.text,
        'Keep this draft',
      );
      adapter.failSave = false;
      await tap(tester, find.widgetWithText(OutlinedButton, 'Save privately'));
      expect(adapter.writes.length, 2);
      expect(find.text('Profile saved privately.'), findsOneWidget);
    },
  );
  testWidgets('native settings load failure offers a bounded explicit retry', (
    tester,
  ) async {
    final adapter = PublicationAdapter()..failLoad = true;
    await mount(tester, adapter);
    expect(adapter.requests.length, 1);
    adapter.failLoad = false;
    await tap(tester, find.widgetWithText(OutlinedButton, 'Try again'));
    expect(field('name'), findsOneWidget);
    expect(adapter.requests.length, 2);
  });
  testWidgets(
    'native identity change hides the private draft and cancels its pending mutation',
    (tester) async {
      final identities = StreamController<AuthIdentity?>();
      addTearDown(identities.close);
      final adapter = PublicationAdapter()
        ..profile = publicProfile()
        ..hold = true;
      identities.add(const AuthIdentity(uid: 'synthetic', verified: true));
      await mount(tester, adapter, identities: identities.stream);
      await tap(tester, find.widgetWithText(OutlinedButton, 'Save privately'));
      expect(adapter.writes.length, 1);
      identities.add(null);
      await settle(tester);
      expect(find.byType(TextFormField), findsNothing);
      expect(
        find.text('Sign in again to manage your public profile.'),
        findsOneWidget,
      );
      expect(adapter.cancelled, isTrue);
    },
  );
  testWidgets('native unverified identity never loads owner settings', (
    tester,
  ) async {
    final adapter = PublicationAdapter();
    await mount(
      tester,
      adapter,
      identities: Stream.value(
        const AuthIdentity(uid: 'synthetic', verified: false),
      ),
    );
    expect(adapter.requests, isEmpty);
    expect(find.byType(TextFormField), findsNothing);
  });
  testWidgets(
    'native Arabic publication fits320px enlarged text with explicit consent',
    (tester) async {
      tester.view.physicalSize = const Size(320, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final adapter = PublicationAdapter()..profile = publicProfile();
      await mount(tester, adapter, language: 'ar', scale: 1.5);
      await tap(tester, find.byType(CheckboxListTile));
      await tap(tester, find.widgetWithText(FilledButton, 'نشر الملف'));
      expect(adapter.writes.single['confirmPublic'], isTrue);
      expect(find.text('تم حفظ الملف العام.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
