import 'package:bookwell/features/profile/data/account_provider.dart';
import 'package:bookwell/features/push/data/push_providers.dart';
import 'support/account_fixture.dart';
import 'dart:async';
import 'package:bookwell/main.dart';
import 'package:bookwell/core/i18n/app_language.dart';
import 'package:bookwell/core/network/api_providers.dart';
import 'package:bookwell/core/network/clinic_client.dart';
import 'package:bookwell/features/auth/data/auth_gateway.dart';
import 'package:bookwell/features/auth/data/auth_providers.dart';
import 'package:bookwell/features/auth/presentation/native_auth_screen.dart';
import 'package:bookwell/features/ai/presentation/native_ai_entry.dart';
import 'package:bookwell/features/home/presentation/native_patient_home.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'hosted_ai_gateway_test.dart' show Adapter;

class Language extends AppLanguage {
  Language(this.value);
  final String value;
  @override
  String build() => value;
}

void main() {
  testWidgets(
    'AI entry is visible on the initial 390px patient viewport without scrolling',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authIdentityProvider.overrideWith((ref) => Stream.value(null)),
          ],
          child: const BookwellApp(),
        ),
      );
      await tester.pumpAndSettle();
      final bounds = tester.getRect(find.byKey(const Key('open-ai-assistant')));
      expect(bounds.top, greaterThan(0));
      expect(bounds.bottom, lessThanOrEqualTo(844));
      expect(
        bounds.bottom,
        lessThanOrEqualTo(
          tester
              .getRect(find.byKey(const Key('clinic-management-sign-in')))
              .top,
        ),
      );
      expect(
        tester
            .getRect(find.byKey(const Key('clinic-management-sign-in')))
            .bottom,
        lessThanOrEqualTo(844),
      );
      expect(tester.takeException(), isNull);
    },
  );

  for (final lang in ['en', 'ar']) {
    testWidgets(
      'patient screen one exposes AI before sign-in and fits $lang 320px enlarged text',
      (tester) async {
        tester.view.physicalSize = const Size(320, 900);
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = 1.6;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              authIdentityProvider.overrideWith((ref) => Stream.value(null)),
              appLanguageProvider.overrideWith(() => Language(lang)),
            ],
            child: const BookwellApp(),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(NativePatientHome), findsOneWidget);
        expect(find.byKey(const Key('open-ai-assistant')), findsOneWidget);
        expect(find.byType(TextFormField), findsNothing);
        await tester.ensureVisible(
          find.byKey(const Key('clinic-management-sign-in')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('clinic-management-sign-in')));
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<NativeAuthScreen>(find.byType(NativeAuthScreen))
              .patientAccess,
          isFalse,
        );
        expect(tester.takeException(), isNull);
      },
    );
  }
  testWidgets(
    'patient draft survives verified sign-in and disclosure without automatic inference',
    (tester) async {
      final changes = StreamController<AuthIdentity?>.broadcast();
      addTearDown(changes.close);
      final adapter = Adapter();
      final client = createClinicClient(
        () async => 'synthetic-bearer',
        transport: Dio()..httpClientAdapter = adapter,
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authIdentityProvider.overrideWith((ref) async* {
              yield null;
              yield* changes.stream;
            }),
            clinicApiProvider('synthetic').overrideWith((ref) => client),
            accountProvider(
              'synthetic',
            ).overrideWith((ref) async => syntheticAccount()),
            nativePushLifecycleProvider(
              'synthetic',
            ).overrideWith((ref) => const Stream<int>.empty()),
          ],
          child: const BookwellApp(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('patient-booking-request')),
        'Find a clinic tomorrow',
      );
      await tester.enterText(
        find.byKey(const Key('patient-contact-name')),
        'Synthetic Patient',
      );
      await tester.enterText(
        find.byKey(const Key('patient-contact-phone')),
        '+١٢٠٢٥٥٥٠١٠٠',
      );
      tester.testTextInput.hide();
      await tester.pumpAndSettle();
      await Scrollable.ensureVisible(
        tester.element(find.byKey(const Key('open-ai-assistant'))),
        alignment: 0.5,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('open-ai-assistant')));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<NativeAuthScreen>(find.byType(NativeAuthScreen))
            .patientAccess,
        isTrue,
      );
      expect(adapter.calls, isEmpty);
      changes.add(const AuthIdentity(uid: 'synthetic', verified: true));
      await tester.pumpAndSettle();
      expect(
        tester.widget<NativeAiEntry>(find.byType(NativeAiEntry)).initialMessage,
        'Find a clinic tomorrow',
      );
      await tester.tap(find.byType(CheckboxListTile));
      await tester.pump();
      await tester.tap(find.text('See provider and privacy'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('ai-message')))
            .controller!
            .text,
        'Find a clinic tomorrow',
      );
      expect(adapter.calls.length, 1);
      expect(adapter.calls.single.path, endsWith('/configuration'));
      expect(adapter.calls.single.data.toString().contains('Synthetic Patient'),isFalse);
      expect(adapter.calls.single.data.toString().contains('+12025550100'),isFalse);
      changes.add(null);
      await tester.pumpAndSettle();
      changes.add(const AuthIdentity(uid:'second',verified:true));
      await tester.pumpAndSettle();
      final switched=tester.widget<NativeAiEntry>(find.byType(NativeAiEntry));
      expect(switched.initialMessage,isEmpty);
      expect(switched.contact,isNull);
      expect(tester.widget<TextField>(find.byKey(const Key('patient-contact-name'))).controller!.text,isEmpty);

      expect(tester.takeException(), isNull);
    },
  );
}
