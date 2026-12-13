import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:bookwell/features/auth/data/firebase_auth_gateway.dart';

/// Real FCM delivery on a fresh owned emulator, without creating/signing in a user.
/// The local bridge is pinned by exact DER; no provider capability enters output.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('actual Android SDK receives a generic provider notification', (
    tester,
  ) async {
    const der = String.fromEnvironment('BOOKWELL_PUSH_BRIDGE_DER');
    const nonce = String.fromEnvironment('BOOKWELL_PUSH_BRIDGE_NONCE');
    if (!Platform.isAndroid || der.isEmpty || nonce.length != 64) {
      throw StateError('owned_android_provider_fixture_required');
    }
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: Center(child: Text('Bookwell push acceptance'))),
      ),
    );
    await FirebaseAuthGateway.create();
    if (FirebaseAuth.instance.currentUser != null) {
      throw StateError('fresh_emulator_without_user_required');
    }
    final messaging = FirebaseMessaging.instance;
    await messaging.setAutoInitEnabled(false);
    final settings = await messaging.getNotificationSettings();
    if (settings.authorizationStatus != AuthorizationStatus.authorized) {
      throw StateError('owned_emulator_notification_permission_required');
    }
    final delivered = Completer<bool>();
    final subscription = FirebaseMessaging.onMessage.listen((message) {
      if (!delivered.isCompleted) {
        delivered.complete(
          message.notification?.title == 'Bookwell' &&
              message.notification?.body ==
                  'You have an update in Bookwell. Open the app to view details.',
        );
      }
    });
    final client = HttpClient()
      ..badCertificateCallback = (certificate, host, port) =>
          host == '127.0.0.1' &&
          port == 19444 &&
          listEquals(certificate.der, base64Decode(der));
    Future<int> post(String path, Map<String, Object> body) async {
      final request = await client.postUrl(
        Uri(scheme: 'https', host: '127.0.0.1', port: 19444, path: path),
      );
      request.headers.contentType = ContentType.json;
      request.headers.set('X-Bookwell-Probe', nonce);
      request.write(jsonEncode(body));
      final response = await request.close();
      await response.drain<void>();
      return response.statusCode;
    }

    var issued = false;
    try {
      // The released backend uses HTTPv1 registration tokens, not FID targets.
      // ignore: deprecated_member_use
      final token = await messaging.getToken().timeout(
        const Duration(seconds: 60),
      );
      if (token == null || token.length < 80) {
        throw StateError('registration_token_unavailable');
      }
      issued = true;
      if (await post('/registration', {
            'token': token,
            'permissionGranted': true,
          }) !=
          202) {
        throw StateError('provider_bridge_failed');
      }
      expect(await delivered.future.timeout(const Duration(seconds: 60)), true);
      if (FirebaseAuth.instance.currentUser != null) {
        throw StateError('provider_probe_created_user');
      }
      // Revoke the exact capability before reporting completion to the bridge.
      // ignore: deprecated_member_use
      await messaging.deleteToken();
      issued = false;
      expect(await post('/received', {'received': true}), 204);
    } finally {
      if (issued) {
        // ignore: deprecated_member_use
        await messaging.deleteToken();
      }
      await subscription.cancel();
      client.close(force: true);
    }
  });
}
