import 'dart:async';
import 'package:bookwell/core/analytics/native_usage.dart';
import 'package:bookwell/core/analytics/native_usage_actions.dart';
import 'package:bookwell/core/analytics/native_usage_provider.dart';
import 'package:bookwell_sdk/bookwell_sdk.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'native_usage_test.dart' show MemoryUsagePreferences;

void main() {
  for (final toggle in [false, true]) {
    test(
      'load results survive; privacy epoch suppresses late metrics: $toggle',
      () async {
        final batches = <UsageBatch>[];
        final usage = NativeUsage(
          preferences: MemoryUsagePreferences(),
          send: (batch) async {
            batches.add(batch);
          },
          platform: UsageEventPlatformEnum.android,
          language: () => UsageEventLanguageEnum.en,
          device: () => UsageEventDeviceEnum.mobile,
        );
        await usage.initialize();
        final container = ProviderContainer(
          overrides: [nativeUsageProvider.overrideWith((ref) async => usage)],
        );
        addTearDown(container.dispose);
        addTearDown(usage.dispose);
        await container.read(nativeUsageProvider.future);
        final pending = Completer<String>();
        final request = FutureProvider<String>(
          (ref) => loadNative(
            ref,
            UsageEventScreenEnum.clinicDirectory,
            () => pending.future,
          ),
        );
        final result = container.read(request.future);
        if (toggle) {
          await usage.setEnabled(false);
          await usage.setEnabled(true);
        }
        pending.complete('private result never sent');
        expect(await result, 'private result never sent');
        await usage.flush();
        expect(batches.length, toggle ? 0 : 1);
        if (!toggle) {
          final event = batches.single.events.single;
          expect(event.event, UsageEventEventEnum.loadComplete);
          expect(event.screen, UsageEventScreenEnum.clinicDirectory);
          expect(event.toJson().toString(), isNot(contains('private result')));
        }
      },
    );
  }
}
