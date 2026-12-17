import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:bookwell/core/network/api_providers.dart';
import 'package:bookwell/core/network/clinic_client.dart';
import 'package:bookwell/core/i18n/app_language.dart';
import 'package:bookwell/core/branding/bookwell_brand.dart';
import 'package:bookwell/features/auth/data/auth_gateway.dart';
import 'package:bookwell/features/auth/data/auth_providers.dart';
import 'package:bookwell/features/staff/presentation/native_team_screen.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class TeamAdapter implements HttpClientAdapter {
  bool failInvite = false;
  final invites = <Map<String, dynamic>>[];
  final deletes = <String>[];
  final requests = <RequestOptions>[];
  final invitation = <String, dynamic>{
    'id': '11111111-1111-4111-8111-111111111111',
    'email': 'staff@example.invalid',
    'role': 'receptionist',
    'status': 'pending',
    'expiresAt': 1800259200000,
  };
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? stream,
    Future<void>? cancel,
  ) async {
    requests.add(options);
    Object result;
    var code = 200;
    if (options.method == 'DELETE') {
      deletes.add(options.uri.path);
      result = {'done': true};
    } else if (options.method == 'POST') {
      final body = Map<String, dynamic>.from(
        (options.data is String
                ? jsonDecode(options.data as String)
                : options.data)
            as Map,
      );
      invites.add(body);
      if (failInvite) {
        code = 503;
        result = {'code': 'temporarily_unavailable', 'requestId': 'synthetic'};
      } else {
        result = {
          'invitation': {
            ...invitation,
            'email': body['email'],
            'role': body['role'],
          },
          'token': 'a' * 43,
        };
      }
    } else if (options.path.endsWith('/staff')) {
      result = {
        'members': [
          {
            'accountId': 1,
            'name': 'Synthetic owner',
            'email': 'owner@example.invalid',
            'role': 'practitioner',
            'isOwner': true,
          },
          {
            'accountId': 2,
            'name': 'Synthetic staff',
            'email': 'staff@example.invalid',
            'role': 'receptionist',
            'isOwner': false,
          },
        ],
        'nextAfter': null,
      };
    } else {
      result = {
        'invitations': [invitation],
        'nextAfter': null,
      };
    }
    return ResponseBody.fromString(
      jsonEncode(result),
      code,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class TeamLanguage extends AppLanguage {
  TeamLanguage(this.language);
  final String language;
  @override
  String build() => language;
}

void main() {
  Future<void> settle(WidgetTester tester) async {
    await tester.pumpAndSettle();
    for (
      var i = 0;
      i < 60 && find.byType(CircularProgressIndicator).evaluate().isNotEmpty;
      i++
    ) {
      await tester.pump(const Duration(milliseconds: 100));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    await tester.pumpAndSettle();
  }

  Future<void> mount(
    WidgetTester tester,
    TeamAdapter adapter, {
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
        key: UniqueKey(),
        overrides: [
          clinicApiProvider('synthetic').overrideWith((ref) => client),
          authIdentityProvider.overrideWith(
            (ref) =>
                identities ??
                Stream.value(
                  const AuthIdentity(uid: 'synthetic', verified: true),
                ),
          ),
          appLanguageProvider.overrideWith(() => TeamLanguage(language)),
        ],
        child: MaterialApp(
          locale: Locale(language),
          supportedLocales: const [Locale('en'), Locale('ar')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          theme: bookwellTheme(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: const NativeTeamScreen(
            uid: 'synthetic',
            clinicId: 12,
            clinicName: 'Synthetic clinic',
          ),
        ),
      ),
    );
    await settle(tester);
  }

  Future<void> tap(WidgetTester tester, Finder target) async {
    await tester.ensureVisible(target);
    await tester.tap(target);
    await settle(tester);
  }

  Future<void> email(WidgetTester tester, String value) async {
    final field = find.byType(TextFormField);
    await tester.ensureVisible(field);
    await tester.tap(field);
    await tester.pumpAndSettle();
    await tester.enterText(field, value);
    await tester.pumpAndSettle();
    expect(tester.widget<TextFormField>(field).controller!.text, value);
  }

  Future<void> invite(WidgetTester tester) async {
    await tap(tester, find.widgetWithText(FilledButton, 'Create invitation'));
    for (
      var i = 0;
      i < 60 &&
          find
              .widgetWithText(FilledButton, 'Please wait…')
              .evaluate()
              .isNotEmpty;
      i++
    ) {
      await tester.pump(const Duration(milliseconds: 100));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    await settle(tester);
  }

  testWidgets(
    'native team only offers non-owner removal and requires confirmation',
    (tester) async {
      final adapter = TeamAdapter();
      await mount(tester, adapter);
      expect(find.text('Synthetic owner'), findsOneWidget);
      expect(
        find.widgetWithText(OutlinedButton, 'Remove access'),
        findsOneWidget,
      );
      await tap(tester, find.widgetWithText(OutlinedButton, 'Remove access'));
      expect(adapter.deletes, isEmpty);
      expect(find.byType(AlertDialog), findsOneWidget);
      await tap(tester, find.widgetWithText(TextButton, 'Cancel'));
      expect(adapter.deletes, isEmpty);
      await tap(tester, find.widgetWithText(OutlinedButton, 'Remove access'));
      await tap(tester, find.widgetWithText(FilledButton, 'Confirm'));
      expect(adapter.deletes, ['/v1/clinics/12/staff/2']);
    },
  );
  testWidgets(
    'native invitation retries retain request intent and expose only a fragment link',
    (tester) async {
      final adapter = TeamAdapter()..failInvite = true;
      await mount(tester, adapter);
      await email(tester, 'staff@example.invalid');
      await invite(tester);
      expect(adapter.invites, hasLength(1));
      expect(
        find.text('We couldn’t complete that request. Please try again.'),
        findsOneWidget,
      );
      adapter.failInvite = false;
      await invite(tester);
      expect(adapter.invites, hasLength(2));
      expect(adapter.invites[0], adapter.invites[1]);
      expect(adapter.invites[0].keys.toSet(), {'email', 'role', 'requestId'});
      expect(adapter.invites[0]['role'], 'practitioner');
      expect(
        find.text(
          'https://app.bookwell.aladdinpop.com/app/#invite=${'a' * 43}',
        ),
        findsOneWidget,
      );
      for (final request in adapter.requests) {
        expect(request.headers['Authorization'], 'Bearer synthetic-token');
        expect(request.followRedirects, isFalse);
        expect(request.uri.path, startsWith('/v1/clinics/12/'));
        expect(request.queryParameters.containsKey('token'), isFalse);
      }
    },
  );
  testWidgets(
    'native invitation revocation needs confirmation and scopes to the clinic',
    (tester) async {
      final adapter = TeamAdapter();
      await mount(tester, adapter);
      await tap(
        tester,
        find.widgetWithText(OutlinedButton, 'Revoke invitation'),
      );
      expect(adapter.deletes, isEmpty);
      await tap(tester, find.widgetWithText(FilledButton, 'Confirm'));
      expect(adapter.deletes, [
        '/v1/clinics/12/invitations/11111111-1111-4111-8111-111111111111',
      ]);
    },
  );
  testWidgets('native team Arabic uses RTL and translated clinic roles', (
    tester,
  ) async {
    await mount(tester, TeamAdapter(), language: 'ar');
    expect(find.text('فريق العيادة'), findsOneWidget);
    expect(find.text('مساعد مكتب العيادة'), findsWidgets);
    expect(find.text('إنشاء دعوة'), findsOneWidget);
    expect(
      Directionality.of(tester.element(find.text('فريق العيادة'))),
      TextDirection.rtl,
    );
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'native team hides private data immediately when the identity changes',
    (tester) async {
      final identities = StreamController<AuthIdentity?>();
      addTearDown(identities.close);
      final mounting = mount(
        tester,
        TeamAdapter(),
        identities: identities.stream,
      );
      identities.add(const AuthIdentity(uid: 'synthetic', verified: true));
      await mounting;
      // Broadcast after the provider has subscribed, if initial stream had not yet delivered.
      if (find.text('Synthetic owner').evaluate().isEmpty) {
        identities.add(const AuthIdentity(uid: 'synthetic', verified: true));
        await settle(tester);
      }
      expect(find.text('Synthetic owner'), findsOneWidget);
      identities.add(null);
      await settle(tester);
      expect(find.text('Synthetic owner'), findsNothing);
      expect(find.text('Synthetic clinic'), findsNothing);
      expect(
        find.text('Sign in again to view your clinic team.'),
        findsOneWidget,
      );
    },
  );
  testWidgets('Arabic staff screen fits a narrow phone with enlarged text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await mount(tester, TeamAdapter(), language: 'ar', scale: 1.5);
    await tester.ensureVisible(find.text('إنشاء دعوة'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(TextFormField), findsOneWidget);
  });
}
