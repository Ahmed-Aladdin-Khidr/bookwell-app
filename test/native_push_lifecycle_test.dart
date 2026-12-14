import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:bookwell/features/push/data/push_lifecycle_source.dart';
import 'package:bookwell/features/push/data/push_providers.dart';
import 'package:bookwell/features/push/domain/push_controller.dart';
import 'native_push_controller_test.dart' as fixtures;

class Signals implements PushLifecycleSource {
  @override
  bool supported = true;
  @override
  String? currentActor = 'alice';
  final rotations = StreamController<void>.broadcast(sync: true);
  final messages = StreamController<void>.broadcast(sync: true);
  final taps = StreamController<void>.broadcast(sync: true);
  final initial = Completer<bool>();
  @override
  Stream<void> get tokenRefresh => rotations.stream;
  @override
  Stream<void> get foreground => messages.stream;
  @override
  Stream<void> get opened => taps.stream;
  @override
  Future<bool> initialMessage() => initial.future;
  Future<void> close() async {
    await rotations.close();
    await messages.close();
    await taps.close();
  }
}

void main() {
  testWidgets(
    'tap routes once, rotation requires consent, and old identity callbacks are ignored',
    (tester) async {
      final source = Signals(),
          store = fixtures.Store(),
          device = fixtures.Device(),
          backend = fixtures.Backend();
      final controller = NativePushController(
        store: store,
        device: device,
        currentActor: () => source.currentActor,
        newId: () => 'local-test-installation',
      );
      final container = ProviderContainer(
        overrides: [
          nativePushLifecycleSourceProvider.overrideWithValue(source),
          nativePushControllerProvider.overrideWithValue(controller),
          nativePushBackendProvider('alice').overrideWithValue(backend),
        ],
      );
      final events = <int>[];
      final subscription = container.listen(
        nativePushLifecycleProvider('alice'),
        (_, value) => value.whenData(events.add),
      );
      await tester.pump();
      source.initial.complete(false);
      source.rotations.add(null);
      await tester.pump();
      expect(device.tokens, 0);
      expect(backend.registrations, 0);
      source.messages.add(null);
      await tester.pump();
      expect(events, isEmpty);
      source.taps.add(null);
      await tester.pump();
      expect(events, [1]);
      await controller.enable('alice', backend, 'en');
      final prompts = device.requests;
      source.rotations.add(null);
      await tester.pump();
      await tester.pump();
      expect(backend.registrations, 2);
      expect(device.requests, prompts);
      source.currentActor = 'bob';
      source.taps.add(null);
      source.rotations.add(null);
      await tester.pump();
      expect(events, [1]);
      expect(backend.registrations, 2);
      subscription.close();
      container.dispose();
      expect(source.taps.hasListener, false);
      expect(source.messages.hasListener, false);
      expect(source.rotations.hasListener, false);
      await source.close();
    },
  );
  testWidgets('late initial notification cannot reopen a disposed identity', (
    tester,
  ) async {
    final source = Signals();
    final actual = ProviderContainer(
          overrides: [
            nativePushLifecycleSourceProvider.overrideWithValue(source),
          ],
        ),
        events = <int>[];
    final subscription = actual.listen(
      nativePushLifecycleProvider('alice'),
      (_, value) => value.whenData(events.add),
    );
    await tester.pump();
    subscription.close();
    actual.dispose();
    source.initial.complete(true);
    await tester.pump();
    expect(events, isEmpty);
    expect(source.taps.hasListener, false);
    await source.close();
  });
}
