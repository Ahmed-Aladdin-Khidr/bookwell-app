import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:bookwell/core/i18n/app_language.dart';
import 'package:bookwell/features/push/data/push_providers.dart';
import 'package:bookwell/features/push/domain/push_controller.dart';
import 'package:bookwell/features/push/presentation/native_push_preferences.dart';
import 'native_push_controller_test.dart' as fixtures;

void main() {
  testWidgets(
    'collapsed preferences do not read server or request permission',
    (tester) async {
      final store = fixtures.Store(),
          device = fixtures.Device(),
          api = fixtures.Backend();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            nativePushControllerProvider.overrideWithValue(
              NativePushController(
                store: store,
                device: device,
                currentActor: () => 'alice',
                newId: () => 'installation',
              ),
            ),
            nativePushBackendProvider('alice').overrideWithValue(api),
          ],
          child: const MaterialApp(
            home: Scaffold(body: NativePushPreferences(uid: 'alice')),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(device.requests, 0);
      expect(device.tokens, 0);
      expect(store.record, isNull);
      await tester.tap(find.text('Device notifications'));
      await tester.pumpAndSettle();
      expect(device.requests, 0);
      expect(device.tokens, 0);
      await tester.tap(find.text('Enable notifications'));
      await tester.pumpAndSettle();
      expect(device.requests, 1);
      expect(store.record!.optedIn, true);
      await tester.tap(find.text('Turn off on this device'));
      await tester.pumpAndSettle();
      expect(store.record!.optedIn, false);
      expect(api.disables, 1);
    },
  );
  testWidgets('Arabic narrow large-text preferences remain usable', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final store = fixtures.Store(),
        device = fixtures.Device(),
        api = fixtures.Backend();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          nativePushControllerProvider.overrideWithValue(
            NativePushController(
              store: store,
              device: device,
              currentActor: () => 'alice',
              newId: () => 'installation',
            ),
          ),
          nativePushBackendProvider('alice').overrideWithValue(api),
        ],
        child: MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(1.3)),
            child: child!,
          ),
          home: const Scaffold(
            body: SingleChildScrollView(
              child: NativePushPreferences(uid: 'alice'),
            ),
          ),
        ),
      ),
    );
    final context = tester.element(find.byType(NativePushPreferences));
    ProviderScope.containerOf(
      context,
    ).read(appLanguageProvider.notifier).toggle();
    await tester.pumpAndSettle();
    await tester.tap(find.text('إشعارات الجهاز'));
    await tester.pumpAndSettle();
    expect(find.text('تفعيل الإشعارات'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
