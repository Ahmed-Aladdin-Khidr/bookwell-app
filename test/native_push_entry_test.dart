import 'dart:async';
import 'package:bookwell/main.dart';
import 'package:bookwell/features/auth/data/auth_gateway.dart';
import 'package:bookwell/features/auth/data/auth_providers.dart';
import 'package:bookwell/features/auth/presentation/native_auth_screen.dart';
import 'package:bookwell/features/home/presentation/native_patient_home.dart';
import 'package:bookwell/features/notifications/presentation/native_notifications_screen.dart';
import 'package:bookwell/features/profile/data/account_provider.dart';
import 'package:bookwell/features/push/data/push_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'notification taps work from patient home and clinic sign-in once, and stop on sign-out',
    (tester) async {
      final identities = StreamController<AuthIdentity?>.broadcast(),
          taps = StreamController<int>.broadcast();
      addTearDown(identities.close);
      addTearDown(taps.close);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authIdentityProvider.overrideWith((ref) async* {
              yield const AuthIdentity(uid: 'synthetic', verified: true);
              yield* identities.stream;
            }),
            accountProvider('synthetic').overrideWith(
              (ref) async => throw StateError('synthetic_profile_unavailable'),
            ),
            nativePushLifecycleProvider(
              'synthetic',
            ).overrideWith((ref) => taps.stream),
          ],
          child: const BookwellApp(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(NativePatientHome), findsOneWidget);
      taps.add(1);
      await tester.pumpAndSettle();
      expect(find.byType(NativeNotificationsScreen), findsOneWidget);
      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await tester.pumpAndSettle();
      expect(find.byType(NativePatientHome), findsOneWidget);
      await tester.ensureVisible(
        find.byKey(const Key('clinic-management-sign-in')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('clinic-management-sign-in')));
      await tester.pumpAndSettle();
      taps.add(2);
      await tester.pumpAndSettle();
      expect(find.byType(NativeNotificationsScreen), findsOneWidget);
      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await tester.pumpAndSettle();
      expect(find.byType(NativeAuthScreen), findsOneWidget);
      identities.add(null);
      taps.add(3);
      await tester.pumpAndSettle();
      expect(find.byType(NativeNotificationsScreen), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    },
  );
}
