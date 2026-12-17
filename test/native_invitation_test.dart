import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:bookwell/core/network/api_providers.dart';
import 'package:bookwell/core/network/clinic_client.dart';
import 'package:bookwell/core/i18n/app_language.dart';
import 'package:bookwell/core/branding/bookwell_brand.dart';
import 'package:bookwell/features/invitations/data/invitation_flow.dart';
import 'package:bookwell/features/profile/presentation/native_profile_panel.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const token = 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
const link = 'https://app.bookwell.aladdinpop.com/app/#invite=$token';

class InvitationAdapter implements HttpClientAdapter {
  bool failPreview = false, failAccept = false, accepted = false;
  final requests = <RequestOptions>[];
  final bodies = <Map<String, dynamic>>[];
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? stream,
    Future<void>? cancel,
  ) async {
    requests.add(options);
    final body = options.data == null
        ? <String, dynamic>{}
        : Map<String, dynamic>.from(
            (options.data is String
                    ? jsonDecode(options.data as String)
                    : options.data)
                as Map,
          );
    bodies.add(body);
    Object data;
    var code = 200;
    final clinic = {
      'clinicId': 12,
      'name': 'Synthetic invited clinic',
      'slug': 'synthetic',
      'timezone': 'UTC',
      'role': 'receptionist',
      'isOwner': false,
    };
    if (options.path.endsWith('/session')) {
      data = {
        'user': {
          'id': 2,
          'name': 'Synthetic staff',
          'email': 'staff@example.invalid',
          'phone': '',
          'language': 'en',
        },
        'clinics': accepted ? [clinic] : [],
      };
    } else if (options.path.endsWith('/preview')) {
      if (failPreview) {
        code = 404;
        data = {
          'code': 'invitation_unavailable',
          'requestId': 'private-detail',
        };
      } else {
        data = {
          'clinicId': 12,
          'clinicName': 'Synthetic invited clinic',
          'role': 'receptionist',
          'expiresAt': 1800259200000,
          'status': accepted ? 'accepted' : 'pending',
        };
      }
    } else if (options.path.endsWith('/accept')) {
      if (failAccept) {
        code = 503;
        data = {
          'code': 'temporarily_unavailable',
          'requestId': 'private-detail',
        };
      } else {
        accepted = true;
        data = clinic;
      }
    } else {
      throw StateError('Unexpected synthetic request');
    }
    return ResponseBody.fromString(
      jsonEncode(data),
      code,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class InviteLanguage extends AppLanguage {
  InviteLanguage(this.language);
  final String language;
  @override
  String build() => language;
}

void main() {
  WidgetController.hitTestWarningShouldBeFatal = true;
  test(
    'native invitation parser accepts only exact first-party fragment links',
    () {
      expect(invitationToken(link), token);
      expect(invitationToken(link.replaceFirst('/app/', '/ar/app/')), token);
      for (final bad in [
        link.replaceFirst('https:', 'http:'),
        link.replaceFirst(
          'app.bookwell.aladdinpop.com',
          'other.example.invalid',
        ),
        link.replaceFirst('/app/', '/contact/'),
        link.replaceFirst('#invite=', '?token='),
        '$link&invite=other',
        link.replaceFirst('https://', 'https://person@'),
        link.replaceFirst('/app/', '/app/?email=private'),
        token,
      ]) {
        expect(invitationToken(bad), isNull);
      }
    },
  );
  Future<void> settle(WidgetTester tester) async {
    await tester.pumpAndSettle();
    for (
      var i = 0;
      i < 60 &&
          find.textContaining('Checking invitation').evaluate().isNotEmpty;
      i++
    ) {
      await tester.pump(const Duration(milliseconds: 100));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder target) async {
    await tester.ensureVisible(target);
    await tester.tap(target);
    await settle(tester);
  }

  Future<void> mount(
    WidgetTester tester,
    InvitationAdapter adapter, {
    String language = 'en',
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
          appLanguageProvider.overrideWith(() => InviteLanguage(language)),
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
          home: const Scaffold(
            body: SafeArea(
              child: SingleChildScrollView(
                padding: EdgeInsets.all(20),
                child: NativeProfilePanel(uid: 'synthetic'),
              ),
            ),
          ),
        ),
      ),
    );
    await settle(tester);
    for (
      var i = 0;
      i < 60 &&
          find
              .text(
                language == 'ar'
                    ? 'هل لديك دعوة لعيادة؟'
                    : 'Have a clinic invitation?',
              )
              .evaluate()
              .isEmpty;
      i++
    ) {
      await tester.pump(const Duration(milliseconds: 100));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    await tap(
      tester,
      find.text(
        language == 'ar' ? 'هل لديك دعوة لعيادة؟' : 'Have a clinic invitation?',
      ),
    );
  }

  Future<void> review(
    WidgetTester tester, {
    String value = link,
    String label = 'Review invitation',
    bool keyboardDone = false,
  }) async {
    final field = find.byType(TextField).first;
    await tester.ensureVisible(field);
    await tester.tap(field);
    await tester.pumpAndSettle();
    await tester.enterText(field, value);
    await tester.pumpAndSettle();
    if (keyboardDone) {
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await settle(tester);
    } else {
      await tap(tester, find.widgetWithText(FilledButton, label));
    }
  }

  testWidgets(
    'native recipient reviews actual clinic without accepting and clears the pasted token',
    (tester) async {
      final adapter = InvitationAdapter();
      await mount(tester, adapter);
      await review(tester);
      expect(find.text('Synthetic invited clinic'), findsOneWidget);
      expect(find.text('Role: Office assistant'), findsOneWidget);
      expect(
        adapter.requests.where((r) => r.path.endsWith('/accept')),
        isEmpty,
      );
      for (final r in adapter.requests) {
        expect(r.uri.host, 'api.bookwell.aladdinpop.com');
        expect(r.queryParameters.containsKey('token'), isFalse);
      }
      await tap(tester, find.widgetWithText(TextButton, 'Dismiss invitation'));
      expect(find.text('Synthetic invited clinic'), findsNothing);
      expect(
        tester.widget<TextField>(find.byType(TextField).first).controller!.text,
        isEmpty,
      );
    },
  );
  testWidgets(
    'native explicit joining persists membership and refreshes the clinic list',
    (tester) async {
      final adapter = InvitationAdapter();
      await mount(tester, adapter);
      await review(tester);
      await tap(tester, find.widgetWithText(FilledButton, 'Join this clinic'));
      for (var i = 0; i < 60 && !adapter.accepted; i++) {
        await tester.pump(const Duration(milliseconds: 100));
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      await settle(tester);
      expect(adapter.accepted, isTrue);
      expect(find.text('Synthetic invited clinic'), findsOneWidget);
      expect(find.text('Office assistant'), findsOneWidget);
      expect(find.text('Join this clinic'), findsNothing);
      final accept = adapter.requests.indexWhere(
        (r) => r.path.endsWith('/accept'),
      );
      expect(adapter.bodies[accept], {'token': token});
      expect(
        adapter.requests.where((r) => r.path.endsWith('/session')).length,
        greaterThanOrEqualTo(2),
      );
    },
  );
  testWidgets(
    'native wrong-account preview is safe and supports retry with the same private token',
    (tester) async {
      final adapter = InvitationAdapter()..failPreview = true;
      await mount(tester, adapter);
      await review(tester);
      expect(find.text('private-detail'), findsNothing);
      expect(find.text('Join this clinic'), findsNothing);
      expect(
        tester.widget<TextField>(find.byType(TextField).first).controller!.text,
        isEmpty,
      );
      adapter.failPreview = false;
      await tap(tester, find.widgetWithText(OutlinedButton, 'Try again'));
      expect(find.text('Synthetic invited clinic'), findsOneWidget);
      final previews = adapter.requests.asMap().entries.where(
        (e) => e.value.path.endsWith('/preview'),
      );
      expect(previews.map((e) => adapter.bodies[e.key]), [
        {'token': token},
        {'token': token},
      ]);
    },
  );
  testWidgets(
    'native uncertain joining retries the same acceptance without premature clinic refresh',
    (tester) async {
      final adapter = InvitationAdapter()..failAccept = true;
      await mount(tester, adapter);
      await review(tester);
      await tap(tester, find.widgetWithText(FilledButton, 'Join this clinic'));
      expect(adapter.accepted, isFalse);
      expect(
        find.text(
          'We couldn’t confirm joining. Try again to check the result safely.',
        ),
        findsOneWidget,
      );
      adapter.failAccept = false;
      await tap(tester, find.widgetWithText(FilledButton, 'Join this clinic'));
      expect(adapter.accepted, isTrue);
      final calls = adapter.requests.asMap().entries.where(
        (e) => e.value.path.endsWith('/accept'),
      );
      expect(calls.map((e) => adapter.bodies[e.key]), [
        {'token': token},
        {'token': token},
      ]);
    },
  );
  testWidgets('native malformed links never contact the invitation endpoint', (
    tester,
  ) async {
    final adapter = InvitationAdapter();
    await mount(tester, adapter);
    await review(tester, value: 'https://other.example.invalid/#invite=$token');
    expect(
      adapter.requests.where((r) => r.path.contains('/invitations/')),
      isEmpty,
    );
    expect(
      find.text('Use the full invitation link shared by your clinic.'),
      findsOneWidget,
    );
  });
  testWidgets('native Arabic invitation preview fits320px enlarged text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await mount(tester, InvitationAdapter(), language: 'ar', scale: 1.5);
    await review(tester, label: 'مراجعة الدعوة', keyboardDone: true);
    await tester.ensureVisible(find.text('الانضمام لهذه العيادة'));
    await tester.pumpAndSettle();
    expect(find.text('الدور: مساعد مكتب العيادة'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
