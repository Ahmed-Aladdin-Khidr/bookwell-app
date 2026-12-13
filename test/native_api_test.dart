import 'dart:convert';
import 'dart:typed_data';
import 'package:bookwell/core/network/clinic_client.dart';
import 'package:bookwell/core/network/api_providers.dart';
import 'package:bookwell/features/profile/data/account_provider.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class FixtureAdapter implements HttpClientAdapter {
  int calls = 0;
  RequestOptions? last;
  int status = 200;
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls++;
    last = options;
    return ResponseBody.fromString(
      jsonEncode({
        'user': {
          'id': 1,
          'name': 'QA',
          'email': 'qa@example.invalid',
          'phone': '',
          'language': 'en',
        },
        'clinics': <Object>[],
      }),
      status,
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
    'generated Riverpod state exposes a typed account through the pinned SDK',
    () async {
      final adapter = FixtureAdapter();
      final client = createClinicClient(
        () async => 'synthetic-token',
        transport: Dio()..httpClientAdapter = adapter,
      );
      final container = ProviderContainer(
        overrides: [
          clinicApiProvider('synthetic').overrideWith((ref) => client),
        ],
      );
      addTearDown(container.dispose);
      final subscription = container.listen(
        accountProvider('synthetic'),
        (_, _) {},
      );
      addTearDown(subscription.close);
      final account = await container.read(accountProvider('synthetic').future);
      expect(account.user.id, 1);
      expect(account.user.name, 'QA');
      expect(adapter.last!.headers['Authorization'], 'Bearer synthetic-token');
      expect(adapter.last!.uri.origin, 'https://api.bookwell.aladdinpop.com');
      expect(adapter.last!.followRedirects, isFalse);
    },
  );
  test('missing identity does not send an authenticated request', () async {
    final adapter = FixtureAdapter();
    final client = createClinicClient(
      () async => null,
      transport: Dio()..httpClientAdapter = adapter,
    );
    await expectLater(
      client.getAccountApi().getAccount(),
      throwsA(isA<DioException>()),
    );
    expect(adapter.calls, 0);
  });
  test('tokens never leave the configured API origin', () async {
    final adapter = FixtureAdapter();
    var tokenRead = false;
    final client = createClinicClient(() async {
      tokenRead = true;
      return 'synthetic-token';
    }, transport: Dio()..httpClientAdapter = adapter);
    for (final origin in [
      'https://untrusted.invalid/v1',
      'https://api.booking.aladdinpop.com/v1',
      'https://bookwell.aladdinpop.com/v1',
      'https://api.bookwell.aladdinpop.com.evil.invalid/v1',
      'https://api.bookwell.aladdinpop.com:8443/v1',
      'https://user@api.bookwell.aladdinpop.com/v1',
    ]) {
      client.dio.options.baseUrl = origin;
      await expectLater(
        client.getAccountApi().getAccount(),
        throwsA(isA<DioException>()),
      );
    }
    expect(adapter.calls, 0);
    expect(tokenRead, isFalse);
  });
  test(
    'redirect responses are errors and cannot forward the bearer token',
    () async {
      final adapter = FixtureAdapter()..status = 302;
      final client = createClinicClient(
        () async => 'synthetic-token',
        transport: Dio()..httpClientAdapter = adapter,
      );
      await expectLater(
        client.getAccountApi().getAccount(),
        throwsA(isA<DioException>()),
      );
      expect(adapter.calls, 1);
      expect(adapter.last!.followRedirects, isFalse);
    },
  );
}
