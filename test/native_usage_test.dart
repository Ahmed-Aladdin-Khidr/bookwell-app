import 'dart:async';
import 'package:bookwell/core/analytics/native_usage.dart';
import 'package:bookwell_sdk/bookwell_sdk.dart';
import 'package:flutter_test/flutter_test.dart';

class MemoryUsagePreferences implements UsagePreferences {
  bool enabled = true, failRead = false, failWrite = false;
  @override
  Future<bool> readEnabled() async {
    if (failRead) throw StateError('private-storage-detail');
    return enabled;
  }

  @override
  Future<bool> writeEnabled(bool value) async {
    if (failWrite) throw StateError('private-storage-detail');
    enabled = value;
    return true;
  }
}

void main() {
  test(
    'native UUIDs are random v4 identities, never an account or persistent ID',
    () {
      final ids = List.generate(20, (_) => randomUsageId());
      expect(ids.toSet().length, 20);
      for (final id in ids) {
        expect(
          id,
          matches(
            RegExp(
              r'^[a-f0-9]{8}-[a-f0-9]{4}-4[a-f0-9]{3}-[89ab][a-f0-9]{3}-[a-f0-9]{12}$',
            ),
          ),
        );
      }
    },
  );
  test(
    'both native platforms serialize fixed shared categories and rotate idle sessions',
    () async {
      for (final platform in [
        UsageEventPlatformEnum.android,
        UsageEventPlatformEnum.ios,
      ]) {
        var now = DateTime.utc(2026);
        final batches = <UsageBatch>[];
        final usage = NativeUsage(
          preferences: MemoryUsagePreferences(),
          send: (batch) async {
            batches.add(batch);
          },
          platform: platform,
          language: () => UsageEventLanguageEnum.ar,
          device: () => UsageEventDeviceEnum.mobile,
          clock: () => now,
        );
        addTearDown(usage.dispose);
        await usage.initialize();
        usage.track(
          UsageEventEventEnum.screenView,
          UsageEventScreenEnum.clinicDirectory,
          duration: -2,
        );
        await usage.flush();
        now = now.add(const Duration(minutes: 30));
        usage.track(
          UsageEventEventEnum.appError,
          UsageEventScreenEnum.app,
          duration: 900000,
          outcome: UsageEventOutcomeEnum.unknown,
        );
        await usage.flush();
        expect(
          batches.first.events.single.session,
          isNot(batches.last.events.single.session),
        );
        expect(batches.first.events.single.duration, 0);
        expect(batches.last.events.single.duration, 300000);
        expect(
          batches.first.events.single.toJson(),
          containsPair('mode', 'native'),
        );
        expect(
          batches.first.events.single.toJson(),
          containsPair('platform', platform.value),
        );
      }
    },
  );
  test('privacy preference read and write failures disable tracking', () async {
    final prefs = MemoryUsagePreferences()..failRead = true;
    var sends = 0;
    final usage = NativeUsage(
      preferences: prefs,
      send: (_) async {
        sends++;
      },
      platform: UsageEventPlatformEnum.android,
      language: () => UsageEventLanguageEnum.en,
      device: () => UsageEventDeviceEnum.mobile,
    );
    addTearDown(usage.dispose);
    await usage.initialize();
    usage.track(UsageEventEventEnum.screenView, UsageEventScreenEnum.profile);
    await usage.flush();
    expect(sends, 0);
    prefs.failRead = false;
    expect(await usage.setEnabled(true), true);
    prefs.failWrite = true;
    expect(await usage.setEnabled(false), false);
    expect(usage.enabled, false);
    usage.track(UsageEventEventEnum.screenView, UsageEventScreenEnum.profile);
    await usage.flush();
    expect(sends, 0);
  });
  test(
    'opt-out clears queued activity and suppresses an old in-flight outcome after re-enabling',
    () async {
      final batches = <UsageBatch>[];
      final usage = NativeUsage(
        preferences: MemoryUsagePreferences(),
        send: (batch) async {
          batches.add(batch);
        },
        platform: UsageEventPlatformEnum.ios,
        language: () => UsageEventLanguageEnum.en,
        device: () => UsageEventDeviceEnum.mobile,
      );
      addTearDown(usage.dispose);
      await usage.initialize();
      final finish = usage.start(
        UsageEventScreenEnum.profile,
        UsageEventActionEnum.saveProfile,
      );
      await usage.setEnabled(false);
      await usage.setEnabled(true);
      finish(UsageEventOutcomeEnum.success);
      await usage.flush();
      expect(batches, isEmpty);
    },
  );
  test(
    'slow delivery has one in-flight request and at most20buffered events',
    () async {
      final batches = <UsageBatch>[], pending = Completer<void>();
      final usage = NativeUsage(
        preferences: MemoryUsagePreferences(),
        send: (batch) async {
          batches.add(batch);
          if (batches.length == 1) await pending.future;
        },
        platform: UsageEventPlatformEnum.android,
        language: () => UsageEventLanguageEnum.en,
        device: () => UsageEventDeviceEnum.mobile,
      );
      addTearDown(usage.dispose);
      await usage.initialize();
      for (var n = 0; n < 100; n++) {
        usage.track(
          UsageEventEventEnum.screenView,
          UsageEventScreenEnum.signin,
        );
      }
      expect(batches.length, 1);
      pending.complete();
      await Future<void>.delayed(Duration.zero);
      await usage.flush();
      expect(batches.length, 2);
      expect(batches.every((b) => b.events.length == 20), true);
    },
  );
  test(
    'leaving an unfinished action records one abandonment and ignores late completion',
    () async {
      final batches = <UsageBatch>[];
      final usage = NativeUsage(
        preferences: MemoryUsagePreferences(),
        send: (batch) async {
          batches.add(batch);
        },
        platform: UsageEventPlatformEnum.ios,
        language: () => UsageEventLanguageEnum.en,
        device: () => UsageEventDeviceEnum.mobile,
      );
      addTearDown(usage.dispose);
      await usage.initialize();
      final finish = usage.start(
        UsageEventScreenEnum.profile,
        UsageEventActionEnum.saveProfile,
      );
      usage.abandonPending();
      finish(UsageEventOutcomeEnum.success);
      await usage.flush();
      expect(batches.single.events.map((e) => e.event), [
        UsageEventEventEnum.actionAttempt,
        UsageEventEventEnum.flowAbandon,
      ]);
    },
  );
  test(
    'transport failure and invalid tutorial steps cannot block product interactions',
    () async {
      var sends = 0;
      final usage = NativeUsage(
        preferences: MemoryUsagePreferences(),
        send: (_) async {
          sends++;
          throw StateError('private-network-details');
        },
        platform: UsageEventPlatformEnum.android,
        language: () => UsageEventLanguageEnum.en,
        device: () => UsageEventDeviceEnum.mobile,
      );
      addTearDown(usage.dispose);
      await usage.initialize();
      usage.track(
        UsageEventEventEnum.tutorialStep,
        UsageEventScreenEnum.clinic,
        step: 13,
      );
      await usage.flush();
      expect(sends, 0);
      usage.track(UsageEventEventEnum.screenView, UsageEventScreenEnum.profile);
      await usage.flush();
      await usage.flush();
      expect(sends, 1);
    },
  );
}
