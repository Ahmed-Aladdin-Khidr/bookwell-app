// Explicitly armed operator-only test. No password, token or provider key in source.
import 'dart:io';
import 'package:bookwell/main.dart' as app;
import 'package:bookwell/core/i18n/app_language.dart';
import 'package:bookwell/features/ai/data/app_attestation.dart';
import 'package:bookwell/features/auth/presentation/native_auth_screen.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;
  binding.allTestsPassed.future.then((passed) {
    if (const bool.fromEnvironment('BOOKWELL_AI_PRODUCTION_ACCEPTANCE')) {
      debugPrint(
        passed
            ? 'BOOKWELL_AI_ACCEPTANCE_PASSED'
            : 'BOOKWELL_AI_ACCEPTANCE_FAILED',
      );
    }
  });
  testWidgets(
    'one operator-armed production AI source answer through native UI',
    (tester) async {
      final previousDeviceInput = binding.shouldPropagateDevicePointerEvents;
      binding.shouldPropagateDevicePointerEvents = true;
      addTearDown(
        () => binding.shouldPropagateDevicePointerEvents = previousDeviceInput,
      );
      app.main();
      Future<void> waitFor(bool Function() ready, Duration duration) async {
        final end = DateTime.now().add(duration);
        while (!ready()) {
          if (DateTime.now().isAfter(end)) fail('operator_preflight_timeout');
          await tester.pump(const Duration(milliseconds: 300));
        }
      }

      Future<void> arm(String name) async {
        final file = File('${Directory.systemTemp.path}/bookwell-ai-$name');
        await waitFor(file.existsSync, const Duration(minutes: 5));
        await file.delete(); // Consume before action; no automatic send retry.
      }

      final sendFile = File('${Directory.systemTemp.path}/bookwell-ai-send');
      if (sendFile.existsSync()) fail('stale_send_arm_must_be_reviewed');
      await waitFor(
        () => Firebase.apps.isNotEmpty,
        const Duration(seconds: 45),
      );
      try {
        await AiAppAttestation.token();
      } catch (_) {
        // Official debug App Check enrollment is an operator preflight, not inference.
      }
      debugPrint('BOOKWELL_AI_WAITING_FOR_MANUAL_QA_SIGN_IN');
      await waitFor(() {
        final u = FirebaseAuth.instance.currentUser;
        return u != null &&
            u.emailVerified &&
            u.email?.toLowerCase() == 'ahmed3laa3132+bookwellqa@gmail.com';
      }, const Duration(minutes: 20));
      binding.shouldPropagateDevicePointerEvents =
          false; // Operator alone arms AI Send.
      final user = FirebaseAuth.instance.currentUser!;
      await user.getIdToken(
        true,
      ); // Refresh claims after normal email verification.
      debugPrint(
        'BOOKWELL_AI_QA_UID:${user.uid}',
      ); // Synthetic account ID, no credential.
      await arm(
        'prepare',
      ); // Operator registers attestation and server UID allowlist.
      final container = ProviderScope.containerOf(
        tester.element(find.byType(NativeAuthScreen).first),
      );
      if (container.read(appLanguageProvider) != 'en') {
        container.read(appLanguageProvider.notifier).toggle();
      }
      await tester.pump(const Duration(milliseconds: 500));
      final skipGuide = find.text('Skip guide');
      if (skipGuide.evaluate().isNotEmpty) {
        await tester.tap(skipGuide);
      }
      await tester.pumpAndSettle();
      final open = find.byKey(const Key('open-ai-assistant')).first;
      await tester.ensureVisible(open);
      await tester.tap(open);
      await tester.pumpAndSettle();
      await tester.tap(find.byType(CheckboxListTile).first);
      await tester.pump();
      await tester.tap(find.text('See provider and privacy'));
      await waitFor(
        () => find.byKey(const Key('ai-provider')).evaluate().isNotEmpty,
        const Duration(seconds: 45),
      );
      debugPrint('BOOKWELL_AI_DISCLOSURE_READY_NO_INFERENCE');
      await tester.enterText(
        find.byKey(const Key('ai-message')),
        'I have an iPhone and cannot find an App Store download. How should I use Bookwell?',
      );
      await tester.pump();
      await arm(
        'send',
      ); // Exactly one deliberate UI submission, after disclosure capture.
      await tester.ensureVisible(find.byKey(const Key('ai-send')));
      await tester.tap(find.byKey(const Key('ai-send')));
      await waitFor(
        () =>
            find.text('Read the source').evaluate().isNotEmpty ||
            find.byKey(const Key('ai-error')).evaluate().isNotEmpty,
        const Duration(seconds: 60),
      );
      debugPrint('BOOKWELL_AI_RESULT_READY_FOR_OPERATOR_REVIEW');
      await arm(
        'finish',
      ); // Capture/review before test teardown. Never repeats inference.
      expect(find.byKey(const Key('ai-error')), findsNothing);
      expect(find.text('Read the source'), findsOneWidget);
      expect(find.textContaining('installable web app'), findsOneWidget);
    },
    skip: !const bool.fromEnvironment('BOOKWELL_AI_PRODUCTION_ACCEPTANCE'),
    timeout: const Timeout(Duration(minutes: 30)),
  );
}
