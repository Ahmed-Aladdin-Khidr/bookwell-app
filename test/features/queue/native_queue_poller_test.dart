import 'dart:async';
import 'package:bookwell/features/queue/data/native_queue_poller.dart';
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
      final poller = NativeQueuePoller<int>(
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
      final poller = NativeQueuePoller<int>(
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
      expect(poller.value.failure, QueueFailure.stale);
      expect(poller.value.data, 1);
      await tester.pump(const Duration(seconds: 29));
      expect(calls, 2);
      await tester.pump(const Duration(seconds: 1));
      expect(calls, 3);
      expect(poller.value.failure, QueueFailure.denied);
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
      final poller = NativeQueuePoller<int>(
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
      expect(poller.value.failure, QueueFailure.unavailable);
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
}
