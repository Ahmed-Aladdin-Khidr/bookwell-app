import 'dart:async';
import 'package:bookwell/core/polling/native_foreground_poller.dart';
import 'package:bookwell_sdk/bookwell_sdk.dart';
import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

DioException failure(int code) => DioException(
  requestOptions: RequestOptions(),
  response: Response(requestOptions: RequestOptions(), statusCode: code),
);
void main() {
  testWidgets(
    'foreground queue never overlaps; background aborts and ignores late private data',
    (tester) async {
      final pending = <Completer<int>>[],
          tokens = <CancelToken>[],
          outcomes = <UsageEventOutcomeEnum>[];
      final poller = NativeForegroundPoller<int>(
        foreground: true,
        begin: (_) =>
            (value) => outcomes.add(value),
        load: (cancel) {
          tokens.add(cancel);
          final c = Completer<int>();
          pending.add(c);
          return c.future;
        },
      );
      poller.start();
      expect(pending.length, 1);
      await tester.pump(const Duration(seconds: 60));
      expect(pending.length, 1);
      poller.didChangeAppLifecycleState(AppLifecycleState.paused);
      expect(tokens.first.isCancelled, true);
      expect(poller.value.busy, false);
      pending.first.complete(99);
      await tester.pump();
      expect(poller.value.data, isNull);
      expect(outcomes, [UsageEventOutcomeEnum.cancelled]);
      poller.didChangeAppLifecycleState(AppLifecycleState.resumed);
      expect(pending.length, 2);
      pending.last.complete(2);
      await tester.pump();
      expect(poller.value.data, 2);
      await tester.pump(const Duration(seconds: 14));
      expect(pending.length, 2);
      await tester.pump(const Duration(seconds: 1));
      expect(pending.length, 3);
      poller.dispose();
      pending.last.complete(999);
      await tester.pump();
      expect(outcomes, [
        UsageEventOutcomeEnum.cancelled,
        UsageEventOutcomeEnum.success,
        UsageEventOutcomeEnum.cancelled,
      ]);
    },
  );
  testWidgets(
    'transient failures retain explicitly stale data with backoff; permission failure clears and stops',
    (tester) async {
      var calls = 0;
      final poller = NativeForegroundPoller<int>(
        foreground: true,
        begin: (_) => (_) {},
        load: (_) async {
          calls++;
          if (calls == 2) throw failure(503);
          if (calls == 3) throw failure(403);
          return 1;
        },
      );
      poller.start();
      await tester.pump();
      expect(poller.value.data, 1);
      await tester.pump(const Duration(seconds: 15));
      expect(poller.value.failure, PollingFailure.stale);
      expect(poller.value.data, 1);
      await tester.pump(const Duration(seconds: 29));
      expect(calls, 2);
      await tester.pump(const Duration(seconds: 1));
      expect(calls, 3);
      expect(poller.value.failure, PollingFailure.denied);
      expect(poller.value.data, isNull);
      poller.refresh();
      await tester.pump(const Duration(minutes: 5));
      expect(calls, 3);
      poller.dispose();
    },
  );
  testWidgets(
    'missing queue supports deliberate retry but terminal own state stops automatic refresh',
    (tester) async {
      var calls = 0;
      final poller = NativeForegroundPoller<int>(
        foreground: true,
        begin: (_) => (_) {},
        terminal: (data) => data == 2,
        load: (_) async {
          calls++;
          if (calls == 1) throw failure(404);
          return 2;
        },
      );
      poller.start();
      await tester.pump();
      expect(poller.value.failure, PollingFailure.unavailable);
      await tester.pump(const Duration(minutes: 1));
      expect(calls, 1);
      poller.refresh();
      await tester.pump();
      expect(poller.value.data, 2);
      await tester.pump(const Duration(minutes: 1));
      expect(calls, 2);
      poller.dispose();
    },
  );
  testWidgets(
    'inbox policy refreshes every30seconds and bounds failure backoff',
    (tester) async {
      var calls = 0;
      final poller = NativeForegroundPoller<int>(
        interval: const Duration(seconds: 30),
        foreground: true,
        begin: (_) => (_) {},
        load: (_) async {
          calls++;
          if (calls == 2 || calls == 3) throw failure(503);
          return calls;
        },
      );
      poller.start();
      await tester.pump();
      expect(calls, 1);
      await tester.pump(const Duration(seconds: 29));
      expect(calls, 1);
      await tester.pump(const Duration(seconds: 1));
      expect(calls, 2);
      expect(poller.value.data, 1);
      expect(poller.value.failure, PollingFailure.stale);
      await tester.pump(const Duration(seconds: 59));
      expect(calls, 2);
      await tester.pump(const Duration(seconds: 1));
      expect(calls, 3);
      await tester.pump(const Duration(seconds: 119));
      expect(calls, 3);
      await tester.pump(const Duration(seconds: 1));
      expect(calls, 4);
      expect(poller.value.data, 4);
      poller.dispose();
    },
  );
}
