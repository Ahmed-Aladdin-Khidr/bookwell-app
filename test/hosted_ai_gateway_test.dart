import 'dart:convert';
import 'dart:typed_data';
import 'package:bookwell/features/ai/data/hosted_ai_gateway.dart';
import 'package:bookwell/features/ai/data/ai_gateway.dart';
import 'package:bookwell/core/network/clinic_client.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

class Adapter implements HttpClientAdapter {
  final calls = <RequestOptions>[];
  int status = 200;
  dynamic result = {'component': 'field_prompt', 'field': 'clinic'};
  @override
  void close({bool force = false}) {}
  @override
  Future<ResponseBody> fetch(
    RequestOptions o,
    Stream<Uint8List>? stream,
    Future<void>? cancel,
  ) async {
    calls.add(o);
    return ResponseBody.fromString(
      jsonEncode(
        o.path.endsWith('configuration')
            ? {
                'disclosureDigest': 'a' * 64,
                'disclosure': {
                  'id': 'synthetic_fixture_01',
                  'providerName': 'Synthetic provider',
                  'modelName': 'No provider',
                  'mode': 'session_bridge',
                  'dataSummary': 'Fixture',
                  'retentionSummary': 'Fixture',
                  'trainingSummary': 'Unverified',
                  'processingSummary': 'Local',
                  'policyUrls': ['https://example.org/privacy'],
                  'checkedAt': '2026-12-16',
                },
              }
            : result,
      ),
      o.path.endsWith('configuration') ? 200 : status,
      headers: {
        'content-type': ['application/json'],
      },
    );
  }
}

void main() {
  test(
    'owned authenticated transport sends attestation once, keeps UI locale separate from reply',
    () async {
      final adapter = Adapter(),
          sdk = createClinicClient(
            () async => 'synthetic-bearer',
            transport: Dio()..httpClientAdapter = adapter,
          );
      var attestations = 0;
      final g = await HostedAiGateway.create(
        dio: sdk.dio,
        readAttestation: () async {
          attestations++;
          return 'synthetic-attestation';
        },
        uiLocale: 'ar',
      );
      final result = await g.submit('Book an appointment', replyLanguage: 'en');
      expect(result, isA<AiMissingField>());
      expect(adapter.calls.length, 2);
      expect(attestations, 1);
      final call = adapter.calls.last;
      expect(call.headers['Authorization'], 'Bearer synthetic-bearer');
      expect(call.headers['X-Firebase-AppCheck'], 'synthetic-attestation');
      expect(call.followRedirects, false);
      expect(call.data['uiLocale'], 'ar');
      expect(call.data['replyLanguage'], 'en');
      expect(call.data['requestId'], matches(RegExp(r'^[a-f0-9-]{36}$')));
    },
  );
  test('timeout/error response never retries or switches provider', () async {
    final adapter = Adapter(),
        sdk = createClinicClient(
          () async => 'synthetic-bearer',
          transport: Dio()..httpClientAdapter = adapter,
        );
    final g = await HostedAiGateway.create(
      dio: sdk.dio,
      readAttestation: () async => 'synthetic',
      uiLocale: 'en',
    );
    adapter.status = 503;
    await expectLater(
      g.submit('Please find clinics'),
      throwsA(isA<DioException>()),
    );
    expect(adapter.calls.length, 2);
  });
  test('failed app attestation stops before sending any turn', () async {
    final adapter = Adapter(),
        sdk = createClinicClient(
          () async => 'synthetic-bearer',
          transport: Dio()..httpClientAdapter = adapter,
        );
    final g = await HostedAiGateway.create(
      dio: sdk.dio,
      readAttestation: () async => throw StateError('not_attested'),
      uiLocale: 'en',
    );
    await expectLater(g.submit('Please find clinics'), throwsStateError);
    expect(adapter.calls.length, 1);
  });
  test('backend cannot hand a patient gateway a clinic schedule', () async {
    final adapter = Adapter(),
        sdk = createClinicClient(
          () async => 'synthetic-bearer',
          transport: Dio()..httpClientAdapter = adapter,
        );
    final g = await HostedAiGateway.create(
      dio: sdk.dio,
      readAttestation: () async => 'synthetic',
      uiLocale: 'en',
    );
    adapter.result = {
      'component': 'schedule_list',
      'clinicId': 1,
      'day': '2026-12-16',
    };
    await expectLater(g.submit('Show schedule today'), throwsFormatException);
  });
  test(
    '429 produces an explicit usage limit without retrying a turn',
    () async {
      final adapter = Adapter(),
          sdk = createClinicClient(
            () async => 'synthetic-bearer',
            transport: Dio()..httpClientAdapter = adapter,
          );
      final gateway = await HostedAiGateway.create(
        dio: sdk.dio,
        readAttestation: () async => 'synthetic',
        uiLocale: 'ar',
      );
      adapter.status = 429;
      await expectLater(
        gateway.submit('Please book'),
        throwsA(isA<AiUsageLimited>()),
      );
      expect(adapter.calls.length, 2);
    },
  );
}
