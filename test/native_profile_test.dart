import 'package:bookwell_sdk/bookwell_sdk.dart';
import 'dart:convert';
import 'dart:typed_data';
import 'package:bookwell/core/network/api_providers.dart';
import 'package:bookwell/core/network/clinic_client.dart';
import 'package:bookwell/core/i18n/app_language.dart';
import 'package:bookwell/core/branding/bookwell_brand.dart';
import 'package:bookwell/features/profile/presentation/native_profile_panel.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class ProfileAdapter implements HttpClientAdapter {
  final user = <String, dynamic>{
    'id': 1,
    'name': 'Synthetic person',
    'email': 'person@example.invalid',
    'phone': '',
    'language': 'en',
  };
  Map<String, dynamic>? saved;
  bool fail = false;
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? stream,
    Future<void>? cancel,
  ) async {
    if (options.method == 'PATCH') {
      saved = Map<String, dynamic>.from(
        (options.data is String
                ? jsonDecode(options.data as String)
                : options.data)
            as Map,
      );
      if (!fail) user.addAll(saved!);
    }
    return ResponseBody.fromString(
      jsonEncode(
        fail
            ? {'code': 'temporarily_unavailable', 'requestId': 'synthetic'}
            : options.method == 'PATCH'
            ? user
            : {'user': user, 'clinics': []},
      ),
      fail ? 503 : 200,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  test(
    'generated profile mutation accepts Arabic without dropping editable fields',
    () async {
      final adapter = ProfileAdapter();
      final client = createClinicClient(
        () async => 'synthetic-token',
        transport: Dio()..httpClientAdapter = adapter,
      );
      final response = await client.getAccountApi().updateProfile(
        profileUpdate: ProfileUpdate(
          name: 'مستخدم تجريبي',
          phone: '',
          language: ProfileUpdateLanguageEnum.en,
        ),
      );
      expect(response.data!.name, 'مستخدم تجريبي');
    },
  );
  Future<void> mount(
    WidgetTester tester,
    ProfileAdapter adapter, {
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
          appLanguageProvider.overrideWith(() => AppLanguageFixture(language)),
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
                child: const NativeProfilePanel(uid: 'synthetic'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    for (
      var attempt = 0;
      attempt < 40 && find.byType(TextFormField).evaluate().isEmpty;
      attempt++
    ) {
      await tester.pump(const Duration(milliseconds: 100));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    expect(find.byType(TextFormField), findsNWidgets(2));
  }

  testWidgets(
    'native profile saves editable Arabic fields through the generated API',
    (tester) async {
      final adapter = ProfileAdapter();
      await mount(tester, adapter);
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Full name'),
        'مستخدم تجريبي',
      );
      final button = find.text('Save profile');
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(adapter.saved, {
        'name': 'مستخدم تجريبي',
        'phone': '',
        'language': 'en',
      });
      expect(find.text('Profile saved.'), findsOneWidget);
    },
  );
  testWidgets('failed save retains entered values and reports a safe message', (
    tester,
  ) async {
    final adapter = ProfileAdapter();
    await mount(tester, adapter);
    adapter.fail = true;
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Full name'),
      'Edited name',
    );
    final button = find.text('Save profile');
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.text('Edited name'), findsOneWidget);
    expect(find.textContaining('could not be saved'), findsOneWidget);
    expect(find.textContaining('temporarily_unavailable'), findsNothing);
  });
  testWidgets('Arabic profile fits320px with enlarged text', (tester) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.8;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await mount(tester, ProfileAdapter(), language: 'ar');
    expect(find.text('ملفك الشخصي'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

class AppLanguageFixture extends AppLanguage {
  AppLanguageFixture(this.language);
  final String language;
  @override
  String build() => language;
}
