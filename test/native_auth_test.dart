import 'package:bookwell_sdk/bookwell_sdk.dart' as sdk;
import 'package:bookwell/features/profile/data/account_provider.dart';
import 'dart:async';
import 'package:bookwell/features/auth/data/auth_gateway.dart';
import 'package:bookwell/features/auth/data/auth_providers.dart';
import 'package:bookwell/features/auth/presentation/native_auth_screen.dart';
import 'package:bookwell/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:webview_flutter/webview_flutter.dart';

class FakeGateway implements AuthGateway {
  final changes = StreamController<AuthIdentity?>.broadcast();
  AuthIdentity? user;
  String? recovered;
  int signIns = 0;
  bool completeSignIn = false, failSignOut = false;
  @override
  Stream<AuthIdentity?> get identities async* {
    yield user;
    yield* changes.stream;
  }

  @override
  Future<void> google() async {}
  @override
  Future<void> signIn(String email, String password) async {
    signIns++;
    if (completeSignIn) {
      user = const AuthIdentity(uid: 'synthetic', verified: false);
      changes.add(user);
    }
  }

  @override
  Future<void> signUp(String email, String password) async {}
  @override
  Future<void> recover(String email) async {
    recovered = email;
  }

  @override
  Future<void> verify() async {}
  @override
  Future<AuthIdentity?> refresh() async {
    user = const AuthIdentity(uid: 'synthetic', verified: true);
    changes.add(user);
    return user;
  }

  @override
  Future<void> signOut() async {
    user = null;
    changes.add(null);
    if (failSignOut) throw StateError('synthetic_sign_out_cleanup_failure');
  }
}

void main() {
  Future<void> mount(WidgetTester tester, FakeGateway gateway) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authGatewayProvider.overrideWith((ref) async => gateway),
          accountProvider('synthetic').overrideWith(
            (ref) async => sdk.Account(
              user: sdk.User(
                id: 1,
                name: 'Synthetic',
                email: 'qa@example.invalid',
                phone: '',
                language: sdk.UserLanguageEnum.en,
              ),
              clinics: [],
            ),
          ),
        ],
        child: const BookwellApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const Key('clinic-management-sign-in')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('clinic-management-sign-in')));
    await tester.pumpAndSettle();
  }

  for (final failSignOut in [false, true]) {
    testWidgets(
      'credentials clear after sign-in and logout (cleanup failure: $failSignOut)',
      (tester) async {
        final gateway = FakeGateway()
          ..completeSignIn = true
          ..failSignOut = failSignOut;
        await mount(tester, gateway);
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Email address'),
          'synthetic@example.invalid',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Password'),
          'synthetic-password-only',
        );
        final signIn = find.text('Sign in');
        await tester.ensureVisible(signIn);
        await tester.tap(signIn);
        await tester.pumpAndSettle();
        expect(gateway.signIns, 1);
        expect(find.text('Check your email'), findsOneWidget);
        final signOut = find.text('Sign out');
        await tester.ensureVisible(signOut);
        await tester.tap(signOut);
        await tester.pumpAndSettle();
        expect(find.byType(TextFormField), findsNWidgets(2));
        final retained = tester
            .widgetList<TextFormField>(find.byType(TextFormField))
            .map((field) => field.controller!.text)
            .toList();
        expect(
          retained,
          everyElement(isEmpty),
          reason:
              'A signed-out screen must not retain prior account credentials',
        );
        expect(gateway.user, isNull);
        expect(tester.takeException(), isNull);
        await gateway.changes.close();
      },
    );
  }

  testWidgets(
    'clinic management action opens native forms without creating a webview',
    (tester) async {
      final gateway = FakeGateway();
      await mount(tester, gateway);
      expect(find.byType(NativeAuthScreen), findsOneWidget);
      expect(find.byType(WebViewWidget), findsNothing);
      expect(find.byType(TextFormField), findsNWidgets(2));
      expect(find.text('Continue with Google'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await gateway.changes.close();
    },
  );
  testWidgets('recovery removes password field and reports neutral outcome', (
    tester,
  ) async {
    final gateway = FakeGateway();
    await mount(tester, gateway);
    final forgot = find.text('Forgot password?');
    await tester.ensureVisible(forgot);
    await tester.tap(forgot);
    await tester.pumpAndSettle();
    expect(find.byType(TextFormField), findsOneWidget);
    await tester.enterText(
      find.byType(TextFormField),
      'person@example.invalid',
    );
    final send = find.text('Send reset link');
    await tester.ensureVisible(send);
    await tester.tap(send);
    await tester.pumpAndSettle();
    expect(gateway.recovered, 'person@example.invalid');
    expect(find.textContaining('If an account exists'), findsOneWidget);
    await gateway.changes.close();
  });
  testWidgets(
    'Arabic direction and labels fit a320px phone with enlarged text',
    (tester) async {
      tester.view.physicalSize = const Size(320, 700);
      tester.platformDispatcher.textScaleFactorTestValue = 1.8;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final gateway = FakeGateway();
      await mount(tester, gateway);
      await tester.tap(find.byTooltip('العربية'));
      await tester.pumpAndSettle();
      expect(find.text('المتابعة باستخدام Google'), findsOneWidget);
      expect(
        Directionality.of(tester.element(find.byType(NativeAuthScreen).first)),
        TextDirection.rtl,
      );
      expect(tester.takeException(), isNull);
      await gateway.changes.close();
    },
  );
  testWidgets(
    'verification refresh opens the native profile only after verification',
    (tester) async {
      final gateway = FakeGateway()
        ..user = const AuthIdentity(uid: 'synthetic', verified: false);
      await mount(tester, gateway);
      expect(find.text('Check your email'), findsOneWidget);
      final button = find.text('I’ve verified my email');
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(find.text('You’re signed in'), findsOneWidget);
      expect(find.text('Your profile'), findsOneWidget);
      await gateway.changes.close();
    },
  );
}
