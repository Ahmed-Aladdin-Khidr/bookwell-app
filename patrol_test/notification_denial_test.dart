import 'dart:io';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patrol/patrol.dart';
import 'package:bookwell/features/auth/data/firebase_auth_gateway.dart';
import 'package:bookwell/features/push/data/push_adapters.dart';
import 'package:bookwell/features/push/data/push_providers.dart';
import 'package:bookwell/features/push/domain/push_controller.dart';
import 'package:bookwell/features/push/presentation/native_push_preferences.dart';
import '../test/native_push_controller_test.dart' as fixtures;

// Actual Android permission UI, isolated synthetic actor/backend, no account signup.
class DenialProbeDevice extends FirebasePushDevice {
  int tokenCalls = 0;
  @override
  Future<String> token() async {
    tokenCalls++;
    throw StateError('denied_permission_must_not_request_a_token');
  }
}

void main() {
  patrolTest(
    'native notification denial leaves inbox usable without registration',
    ($) async {
      final tester = $.tester;
      if (!Platform.isAndroid) {
        throw StateError('owned_android_fixture_required');
      }
      await FirebaseAuthGateway.create();
      expect(FirebaseAuth.instance.currentUser, isNull);
      await FirebaseMessaging.instance.setAutoInitEnabled(false);
      final device = DenialProbeDevice(),
          store = fixtures.Store(),
          api = fixtures.Backend();
      expect(
        await device.permission(),
        false,
        reason: 'Harness must reset only the owned QA notification permission',
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            nativePushControllerProvider.overrideWithValue(
              NativePushController(
                store: store,
                device: device,
                currentActor: () => 'permission-qa',
                newId: () => 'permission-installation',
              ),
            ),
            nativePushBackendProvider('permission-qa').overrideWithValue(api),
          ],
          child: const MaterialApp(
            home: Scaffold(body: NativePushPreferences(uid: 'permission-qa')),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Device notifications'));
      await tester.pumpAndSettle();
      expect(device.tokenCalls, 0);
      await tester.tap(find.text('Enable notifications'));
      // Native selectors own the OS boundary; no coordinate or external ADB tap.
      await tester.pump();
      expect(
        await $.platform.mobile.isPermissionDialogVisible(
          timeout: const Duration(seconds: 30),
        ),
        true,
      );
      await $.platform.mobile.denyPermission();
      await tester.pumpAndSettle(
        const Duration(milliseconds: 100),
        EnginePhase.sendSemanticsUpdate,
        const Duration(seconds: 90),
      );
      expect(
        find.text(
          'Push is unavailable or permission was not granted. Your in-app inbox still works.',
        ),
        findsOneWidget,
      );
      expect(await device.permission(), false);
      expect(device.tokenCalls, 0);
      expect(api.registrations, 0);
      expect(store.record, isNull);
      expect(FirebaseMessaging.instance.isAutoInitEnabled, false);
      expect(FirebaseAuth.instance.currentUser, isNull);
    },
  );
}
