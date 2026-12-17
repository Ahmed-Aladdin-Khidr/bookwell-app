import 'package:bookwell/features/patient_contact/domain/patient_contact.dart';
import 'dart:async';
import 'package:bookwell_sdk/bookwell_sdk.dart' as sdk;
import 'package:bookwell/features/profile/data/account_provider.dart';
import 'support/account_fixture.dart';
import 'dart:convert';
import 'dart:typed_data';
import 'package:bookwell/core/network/api_providers.dart';
import 'package:bookwell/core/network/clinic_client.dart';
import 'package:bookwell/features/auth/data/auth_gateway.dart';
import 'package:bookwell/features/auth/data/auth_providers.dart';
import 'package:bookwell/features/ai/presentation/native_ai_entry.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'hosted_ai_gateway_test.dart' show Adapter;

class DeniedConfiguration implements HttpClientAdapter {
  @override
  void close({bool force = false}) {}
  @override
  Future<ResponseBody> fetch(
    RequestOptions o,
    Stream<Uint8List>? stream,
    Future<void>? cancel,
  ) async => ResponseBody.fromString(
    jsonEncode({'error': 'forbidden'}),
    403,
    headers: {
      'content-type': ['application/json'],
    },
  );
}

void main() {
  for (final denied in [false, true]) {
    testWidgets(
      'provider disclosure button handles ${denied ? 'denial' : 'success'} without gesture or async exceptions',
      (tester) async {
        final client = createClinicClient(
          () async => 'synthetic-bearer',
          transport: Dio()
            ..httpClientAdapter = denied ? DeniedConfiguration() : Adapter(),
        );
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              authIdentityProvider.overrideWith(
                (ref) => Stream.value(
                  const AuthIdentity(uid: 'synthetic', verified: true),
                ),
              ),
              clinicApiProvider('synthetic').overrideWith((ref) => client),
              accountProvider(
                'synthetic',
              ).overrideWith((ref) async => syntheticAccount()),
            ],
            child: const MaterialApp(home: NativeAiEntry(uid: 'synthetic',contact:PatientContactDraft(name:'Synthetic Patient',phone:'+12025550100'))),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byType(CheckboxListTile));
        await tester.pump();
        await tester.tap(find.text('See provider and privacy'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        if (denied) {
          expect(
            find.textContaining('temporarily unavailable'),
            findsOneWidget,
          );
        } else {
          expect(find.byKey(const Key('ai-provider')), findsOneWidget);
        }
      },
    );
  }
  testWidgets(
    'first AI use waits for shared account session before fetching provider configuration',
    (tester) async {
      final session = Completer<sdk.Account>();
      final adapter = Adapter();
      final client = createClinicClient(
        () async => 'synthetic-bearer',
        transport: Dio()..httpClientAdapter = adapter,
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authIdentityProvider.overrideWith(
              (ref) => Stream.value(
                const AuthIdentity(uid: 'synthetic', verified: true),
              ),
            ),
            clinicApiProvider('synthetic').overrideWith((ref) => client),
            accountProvider('synthetic').overrideWith((ref) => session.future),
          ],
          child: const MaterialApp(home: NativeAiEntry(uid: 'synthetic',contact:PatientContactDraft(name:'Synthetic Patient',phone:'+12025550100'))),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byType(CheckboxListTile));
      await tester.pump();
      await tester.tap(find.text('See provider and privacy'));
      await tester.pump();
      expect(adapter.calls, isEmpty);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      session.complete(syntheticAccount());
      await tester.pumpAndSettle();
      expect(adapter.calls.length, 1);
      expect(adapter.calls.single.path, endsWith('/configuration'));
      expect(find.byKey(const Key('ai-provider')), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
