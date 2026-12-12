import 'dart:convert';
import 'dart:typed_data';
import 'package:bookwell/core/network/api_providers.dart';
import 'package:bookwell/core/network/clinic_client.dart';
import 'package:bookwell/core/i18n/app_language.dart';
import 'package:bookwell/core/branding/bookwell_brand.dart';
import 'package:bookwell/features/clinics/presentation/native_clinic_panel.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class ClinicAdapter implements HttpClientAdapter {
  bool fail = false;
  final bodies = <Map<String, dynamic>>[];
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? stream,
    Future<void>? cancel,
  ) async {
    final body = Map<String, dynamic>.from(
      (options.data is String
              ? jsonDecode(options.data as String)
              : options.data)
          as Map,
    );
    bodies.add(body);
    return ResponseBody.fromString(
      jsonEncode(
        fail
            ? {'code': 'temporarily_unavailable', 'requestId': 'synthetic'}
            : {
                'clinicId': 7,
                'name': body['name'],
                'slug': 'synthetic-clinic',
                'timezone': body['timezone'],
                'role': 'practitioner',
                'isOwner': true,
              },
      ),
      fail ? 503 : 201,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class ClinicLanguage extends AppLanguage {
  ClinicLanguage(this.value);
  final String value;
  @override
  String build() => value;
}

void main() {
  Future<void> mount(
    WidgetTester tester,
    ClinicAdapter adapter, {
    String language = 'en',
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
          appLanguageProvider.overrideWith(() => ClinicLanguage(language)),
        ],
        child: MaterialApp(
          theme: bookwellTheme(),
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Directionality(
                textDirection: language == 'ar'
                    ? TextDirection.rtl
                    : TextDirection.ltr,
                child: const NativeClinicPanel(
                  uid: 'synthetic',
                  accountId: 1,
                  clinics: [],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(ExpansionTile));
    await tester.pumpAndSettle();
  }

  Future<void> editName(WidgetTester tester, String value) async {
    final field = find.widgetWithText(TextFormField, 'Clinic name');
    await tester.ensureVisible(field);
    await tester.tap(field);
    await tester.pumpAndSettle();
    await tester.enterText(field, value);
    await tester.pumpAndSettle();
    expect(tester.widget<TextFormField>(field).controller!.text, value);
  }

  Future<void> submit(WidgetTester tester) async {
    final button = find.byType(FilledButton);
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
    for (
      var attempt = 0;
      attempt < 40 &&
          find.widgetWithText(FilledButton, 'Creating…').evaluate().isNotEmpty;
      attempt++
    ) {
      await tester.pump(const Duration(milliseconds: 100));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNotNull,
    );
  }

  testWidgets(
    'native clinic setup submits only clinic fields and displays server-owned membership',
    (tester) async {
      final adapter = ClinicAdapter();
      await mount(tester, adapter);
      await editName(tester, 'عيادة تجريبية');
      await submit(tester);
      expect(adapter.bodies.single.keys.toSet(), {
        'name',
        'timezone',
        'requestId',
      });
      expect(adapter.bodies.single['timezone'], 'UTC');
      expect(
        adapter.bodies.single['requestId'],
        matches(RegExp(r'^[a-zA-Z0-9_-]{16,64}$')),
      );
      expect(find.text('عيادة تجريبية'), findsOneWidget);
      expect(find.text('Owner'), findsOneWidget);
      expect(
        find.text('Clinic created. Your workspace is private.'),
        findsOneWidget,
      );
    },
  );
  testWidgets(
    'uncertain failure retains the request identifier until the creation intent changes',
    (tester) async {
      final adapter = ClinicAdapter()..fail = true;
      await mount(tester, adapter);
      await editName(tester, 'Synthetic clinic');
      await submit(tester);
      await submit(tester);
      expect(adapter.bodies[0]['requestId'], adapter.bodies[1]['requestId']);
      expect(find.text('Synthetic clinic'), findsOneWidget);
      expect(find.textContaining('could not be created'), findsOneWidget);
      await editName(tester, 'Another clinic');
      await submit(tester);
      expect(adapter.bodies[2]['name'], 'Another clinic');
      expect(
        adapter.bodies[2]['requestId'],
        isNot(adapter.bodies[1]['requestId']),
      );
      adapter.fail = false;
      await submit(tester);
      expect(adapter.bodies[3]['requestId'], adapter.bodies[2]['requestId']);
      expect(find.text('Owner'), findsOneWidget);
    },
  );
  testWidgets('empty clinic names do not send a creation request', (
    tester,
  ) async {
    final adapter = ClinicAdapter();
    await mount(tester, adapter);
    await editName(tester, '   ');
    await submit(tester);
    expect(adapter.bodies, isEmpty);
    expect(find.text('Enter your clinic name.'), findsOneWidget);
  });
  testWidgets('Arabic clinic form fits320px enlarged text', (tester) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.8;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await mount(tester, ClinicAdapter(), language: 'ar');
    expect(find.text('عياداتك'), findsOneWidget);
    expect(find.widgetWithText(TextFormField, 'اسم العيادة'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
