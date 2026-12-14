import 'dart:convert';
import 'dart:io';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patrol/patrol.dart';
import 'package:bookwell/features/auth/data/firebase_auth_gateway.dart';
import 'package:bookwell/features/push/data/push_adapters.dart';
import 'package:bookwell/features/push/data/push_lifecycle_source.dart';
import 'package:bookwell/features/push/data/push_providers.dart';
import 'package:bookwell/features/push/domain/push_controller.dart';
import 'package:bookwell/features/push/presentation/native_push_preferences.dart';

const actor = 'synthetic-native-lifecycle';

class NativeSignals extends FirebasePushLifecycleSource {
  @override
  String? get currentActor => actor;
}

class Bridge implements PushBackend {
  Bridge(this.client, this.nonce);
  final HttpClient client;
  final String nonce;
  int registrations = 0, versionValue = 0;
  Future<Map<String, dynamic>> post(
    String path,
    Map<String, Object> body,
  ) async {
    final req = await client.postUrl(Uri.parse('https://127.0.0.1:19444$path'));
    req.headers.contentType = ContentType.json;
    req.headers.set('X-Bookwell-Probe', nonce);
    req.write(jsonEncode(body));
    final response = await req.close();
    final data = await utf8.decoder.bind(response).join();
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw StateError('local_lifecycle_bridge_failed');
    }
    return data.isEmpty ? {} : jsonDecode(data) as Map<String, dynamic>;
  }

  @override
  Future<bool> available() async => true;
  @override
  Future<int> version(String id) async => versionValue;
  @override
  Future<int> register(
    String id,
    int version,
    String token,
    String language,
  ) async {
    final result = await post('/register', {'token': token});
    registrations++;
    return versionValue = result['version'] as int;
  }

  @override
  Future<int> disable(String id, int version) async {
    final result = await post('/disable', {});
    return versionValue = result['version'] as int;
  }

  @override
  Future<void> test(String id) async {
    await post('/schedule', {});
  }
}

class LifecycleView extends ConsumerWidget {
  const LifecycleView({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final opened =
        ref.watch(nativePushLifecycleProvider(actor)).asData?.value ?? 0;
    return MaterialApp(
      home: Scaffold(
        body: SafeArea(
          child: SingleChildScrollView(
            child: Column(
              children: [
                Text('Inbox opened: $opened'),
                const NativePushPreferences(uid: actor),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

void main() {
  patrolTest(
    'real Android notification resumes the app, opens inbox and revokes opted-out capability',
    ($) async {
      if (!Platform.isAndroid) throw StateError('owned_android_required');
      const der = String.fromEnvironment('BOOKWELL_PUSH_BRIDGE_DER'),
          nonce = String.fromEnvironment('BOOKWELL_PUSH_BRIDGE_NONCE');
      if (der.isEmpty || nonce.length != 64) {
        throw StateError('pinned_local_bridge_required');
      }
      await FirebaseAuthGateway.create();
      expect(FirebaseAuth.instance.currentUser, isNull);
      await FirebaseMessaging.instance.setAutoInitEnabled(false);
      final client = HttpClient()
        ..badCertificateCallback = (cert, host, port) =>
            host == '127.0.0.1' &&
            port == 19444 &&
            listEquals(cert.der, base64Decode(der));
      final bridge = Bridge(client, nonce),
          device = FirebasePushDevice(),
          store = SharedPushStore();
      final controller = NativePushController(
        store: store,
        device: device,
        currentActor: () => actor,
        newId: pushUuid,
      );
      try {
        await $.tester.pumpWidget(
          ProviderScope(
            overrides: [
              nativePushLifecycleSourceProvider.overrideWithValue(
                NativeSignals(),
              ),
              nativePushControllerProvider.overrideWithValue(controller),
              nativePushBackendProvider(actor).overrideWithValue(bridge),
            ],
            child: const LifecycleView(),
          ),
        );
        await $.tester.pumpAndSettle();
        await $.tester.tap(find.text('Device notifications'));
        await $.tester.pumpAndSettle();
        await $.tester.tap(find.text('Enable notifications'));
        await $.tester.pump();
        if (await $.platform.mobile.isPermissionDialogVisible(
          timeout: const Duration(seconds: 10),
        )) {
          await $.platform.mobile.grantPermissionWhenInUse();
        }
        for (
          var i = 0;
          i < 90 && find.text('Turn off on this device').evaluate().isEmpty;
          i++
        ) {
          await $.tester.pump(const Duration(milliseconds: 500));
          await Future<void>.delayed(const Duration(milliseconds: 500));
        }
        expect(find.text('Turn off on this device'), findsOneWidget);
        expect((await store.read())?.optedIn, true);
        expect(bridge.registrations, greaterThanOrEqualTo(1));
        await bridge.post('/schedule', {});
        await $.platform.mobile.pressHome();
        await Future<void>.delayed(const Duration(seconds: 8));
        await $.platform.mobile.openNotifications();
        await $.platform.android.tapOnNotificationBySelector(
          AndroidSelector(text: 'Bookwell'),
          timeout: const Duration(seconds: 45),
        );
        for (
          var i = 0;
          i < 40 && find.text('Inbox opened: 1').evaluate().isEmpty;
          i++
        ) {
          await $.tester.pump(const Duration(milliseconds: 250));
          await Future<void>.delayed(const Duration(milliseconds: 250));
        }
        expect(find.text('Inbox opened: 1'), findsOneWidget);
        await bridge.post('/opened', {'opened': true});
        await $.tester.tap(find.text('Turn off on this device'));
        await $.tester.pumpAndSettle();
        expect((await store.read())?.optedIn, false);
        expect(FirebaseAuth.instance.currentUser, isNull);
      } finally {
        await device.removeToken();
        client.close(force: true);
      }
    },
  );
}
