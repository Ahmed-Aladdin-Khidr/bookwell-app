import 'package:bookwell/core/analytics/native_usage.dart';
import 'package:bookwell/core/analytics/native_usage_provider.dart';
import 'package:bookwell/core/branding/bookwell_brand.dart';
import 'package:bookwell/core/i18n/app_language.dart';
import 'package:bookwell/features/guide/presentation/native_workspace_guide.dart';
import 'package:bookwell_sdk/bookwell_sdk.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'native_directory_test.dart' show DirectoryLanguage;
import 'native_usage_test.dart' show MemoryUsagePreferences;

void main() {
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 30));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
    }
    await tester.pumpAndSettle();
  }

  Future<NativeUsage> mount(
    WidgetTester tester, {
    bool seen = false,
    String language = 'en',
    List<UsageBatch>? batches,
    ValueNotifier<String?>? identity,
  }) async {
    SharedPreferences.setMockInitialValues({
      if (seen) workspaceGuidePreference: true,
    });
    final usage = NativeUsage(
      preferences: MemoryUsagePreferences()..enabled = batches != null,
      platform: UsageEventPlatformEnum.android,
      language: () => language == 'ar'
          ? UsageEventLanguageEnum.ar
          : UsageEventLanguageEnum.en,
      device: () => UsageEventDeviceEnum.mobile,
      send: (batch) async {
        batches?.add(batch);
      },
    );
    await usage.initialize();
    addTearDown(usage.dispose);
    Widget host(String? uid) => NativeGuideHost(
      uid: uid,
      child: Scaffold(
        body: SafeArea(
          child: ListView(
            children: [
              const NativeGuideReplay(),
              for (final target in guideTargets)
                NativeGuideTarget(
                  target: target,
                  child: OutlinedButton(onPressed: () {}, child: Text(target)),
                ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          nativeUsageProvider.overrideWith((ref) async => usage),
          appLanguageProvider.overrideWith(() => DirectoryLanguage(language)),
        ],
        child: MaterialApp(
          theme: bookwellTheme(),
          home: identity == null
              ? host('synthetic')
              : ValueListenableBuilder<String?>(
                  valueListenable: identity,
                  builder: (_, uid, _) => host(uid),
                ),
        ),
      ),
    );
    await settle(tester);
    return usage;
  }

  bool highlighted(WidgetTester tester, String target) {
    final box = find
        .ancestor(of: find.text(target), matching: find.byType(DecoratedBox))
        .first;
    return (tester.widget<DecoratedBox>(box).decoration as BoxDecoration)
            .border !=
        null;
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await settle(tester);
  }

  testWidgets(
    'native guide highlights actual targets, advances and stores only a device version flag',
    (tester) async {
      final batches = <UsageBatch>[];
      final usage = await mount(tester, batches: batches);
      expect(highlighted(tester, 'clinics'), isTrue);
      for (final target in ['appointments', 'notifications', 'account']) {
        await tester.tap(find.text('Next'));
        await settle(tester);
        expect(highlighted(tester, target), isTrue);
      }
      await tester.tap(find.text('Done'));
      await settle(tester);
      expect(find.text('Manage your profile'), findsNothing);
      expect(highlighted(tester, 'account'), isFalse);
      final preferences = await SharedPreferences.getInstance();
      expect(preferences.getKeys(), {workspaceGuidePreference});
      expect(preferences.getBool(workspaceGuidePreference), isTrue);
      await usage.flush();
      final events = batches.expand((batch) => batch.events).toList();
      expect(
        events.where(
          (event) => event.event == UsageEventEventEnum.tutorialStart,
        ),
        hasLength(1),
      );
      expect(
        events.where(
          (event) => event.event == UsageEventEventEnum.tutorialStep,
        ),
        hasLength(4),
      );
      expect(
        events.where(
          (event) => event.event == UsageEventEventEnum.tutorialComplete,
        ),
        hasLength(1),
      );
      await close(tester);
    },
  );
  testWidgets('remembered guide can replay and skip', (tester) async {
    await mount(tester, seen: true);
    expect(find.text('Find your clinic'), findsNothing);
    await tester.tap(find.text('Show me around'));
    await settle(tester);
    expect(find.text('Find your clinic'), findsOneWidget);
    await tester.tap(find.text('Skip guide'));
    await settle(tester);
    expect(find.text('Find your clinic'), findsNothing);
    expect(highlighted(tester, 'clinics'), isFalse);
    await close(tester);
  });
  testWidgets(
    'sign-out clears guide and highlights without a completed event',
    (tester) async {
      final identity = ValueNotifier<String?>('synthetic'),
          batches = <UsageBatch>[];
      addTearDown(identity.dispose);
      final usage = await mount(tester, identity: identity, batches: batches);
      identity.value = null;
      await settle(tester);
      expect(find.text('Find your clinic'), findsNothing);
      expect(highlighted(tester, 'clinics'), isFalse);
      await usage.flush();
      expect(
        batches
            .expand((batch) => batch.events)
            .where(
              (event) => event.event == UsageEventEventEnum.tutorialComplete,
            ),
        isEmpty,
      );
      await close(tester);
    },
  );
  testWidgets(
    'Arabic guide remains skippable at narrow enlarged text and respects analytics opt-out',
    (tester) async {
      tester.view.physicalSize = const Size(320, 850);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      tester.platformDispatcher.textScaleFactorTestValue = 1.25;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final batches = <UsageBatch>[];
      final usage = await mount(tester, language: 'ar', batches: batches);
      await usage.flush();
      await usage.setEnabled(false);
      final count = batches.length;
      final skip = find.text('تخطي الدليل');
      await tester.ensureVisible(skip);
      await tester.tap(skip);
      await settle(tester);
      await usage.flush();
      expect(find.text('ابحث عن عيادتك'), findsNothing);
      expect(batches.length, count);
      expect(tester.takeException(), isNull);
      await close(tester);
    },
  );
}
