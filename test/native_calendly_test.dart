import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:bookwell/core/network/api_providers.dart';
import 'package:bookwell/core/network/clinic_client.dart';
import 'package:bookwell/core/branding/bookwell_brand.dart';
import 'package:bookwell/core/i18n/app_language.dart';
import 'package:bookwell/features/auth/data/auth_gateway.dart';
import 'package:bookwell/features/auth/data/auth_providers.dart';
import 'package:bookwell/features/calendly/presentation/native_calendly_screen.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class Adapter implements HttpClientAdapter {
  final commands = <Map<String, dynamic>>[];
  bool connected = true;
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? stream,
    Future<void>? cancel,
  ) async {
    if (options.method == 'DELETE') {
      final body = options.data is String
          ? jsonDecode(options.data)
          : options.data;
      commands.add(Map<String, dynamic>.from(body as Map));
      connected = false;
    }
    return ResponseBody.fromString(
      jsonEncode({
        'status': connected ? 'connected' : 'not_connected',
        'version': connected ? 2 : 3,
        'providerName': connected ? 'Synthetic clinician' : null,
        'providerEmail': connected ? 'synthetic@example.invalid' : null,
        'connectedAt': connected ? 1800000000000 : null,
        'authorizationExpiresAt': null,
        'revocationPending': false,
      }),
      200,
      headers: {
        'content-type': ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class TestLanguage extends AppLanguage {
  TestLanguage(this.language);
  final String language;
  @override
  String build() => language;
}

void main() {
  setUp(
    () => SharedPreferences.setMockInitialValues({
      'bookwell.analytics.optOut': true,
    }),
  );
  Future<void> mount(
    WidgetTester tester,
    Adapter adapter, {
    String language = 'en',
    Stream<AuthIdentity?>? identities,
    double scale = 1,
  }) async {
    final client = createClinicClient(
      () async => 'synthetic-token',
      transport: Dio()..httpClientAdapter = adapter,
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          clinicApiProvider('synthetic').overrideWith((ref) => client),
          authIdentityProvider.overrideWith(
            (ref) =>
                identities ??
                Stream.value(
                  const AuthIdentity(uid: 'synthetic', verified: true),
                ),
          ),
          appLanguageProvider.overrideWith(() => TestLanguage(language)),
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
          home: const NativeCalendlyScreen(uid: 'synthetic', clinicId: 7),
        ),
      ),
    );
    await tester.pumpAndSettle();
    for (
      var i = 0;
      i < 30 && find.byType(CircularProgressIndicator).evaluate().isNotEmpty;
      i++
    ) {
      await tester.pump(const Duration(milliseconds: 100));
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    await tester.pumpAndSettle();
  }

  testWidgets(
    'requires explicit versioned disconnect and cancel preserves the connection',
    (tester) async {
      final adapter = Adapter();
      await mount(tester, adapter);
      expect(find.text('synthetic@example.invalid'), findsOneWidget);
      expect(adapter.commands, isEmpty);
      await tester.ensureVisible(find.text('Disconnect Calendly'));
      await tester.tap(find.text('Disconnect Calendly'));
      await tester.pumpAndSettle();
      expect(adapter.commands, isEmpty);
      await tester.ensureVisible(find.text('Keep connection'));
      await tester.tap(find.text('Keep connection'));
      await tester.pumpAndSettle();
      expect(adapter.commands, isEmpty);
      await tester.tap(find.text('Disconnect Calendly'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Confirm disconnect'));
      await tester.tap(find.text('Confirm disconnect'));
      await tester.pumpAndSettle();
      expect(adapter.commands.single, containsPair('confirmDisconnect', true));
      expect(adapter.commands.single, containsPair('expectedVersion', 2));
      expect(
        adapter.commands.single['requestId'],
        matches(RegExp(r'^[a-f0-9-]{36}$')),
      );
    },
  );
  testWidgets(
    'Arabic enlarged text stays scrollable without layout exceptions',
    (tester) async {
      tester.view.physicalSize = const Size(320, 850);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await mount(tester, Adapter(), language: 'ar', scale: 1.5);
      expect(find.text('ربط حسابك في Calendly'), findsOneWidget);
      await tester.ensureVisible(find.text('تحديث الحالة'));
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'revoked identity immediately hides provider details and commands',
    (tester) async {
      final identities = StreamController<AuthIdentity?>.broadcast();
      addTearDown(identities.close);
      final adapter = Adapter();
      Stream<AuthIdentity?> sequence() async* {
        yield const AuthIdentity(uid: 'synthetic', verified: true);
        yield* identities.stream;
      }

      await mount(tester, adapter, identities: sequence());
      expect(find.text('synthetic@example.invalid'), findsOneWidget);
      identities.add(null);
      await tester.pumpAndSettle();
      expect(find.text('synthetic@example.invalid'), findsNothing);
      expect(find.text('Disconnect Calendly'), findsNothing);
      expect(adapter.commands, isEmpty);
    },
  );
}
