import 'package:flutter_test/flutter_test.dart';
import 'package:bookwell/features/push/domain/push_controller.dart';

class Store implements PushStore {
  PushRecord? record;
  @override
  Future<PushRecord?> read() async => record;
  @override
  Future<void> write(PushRecord value) async {
    record = value;
  }
}

class Device implements PushDevice {
  bool granted = true;
  int requests = 0, tokens = 0, removals = 0;
  @override
  bool get supported => true;
  @override
  Future<bool> permission({bool request = false}) async {
    if (request) requests++;
    return granted;
  }

  @override
  Future<String> token() async {
    tokens++;
    return 'private-provider-capability';
  }

  @override
  Future<void> removeToken() async {
    removals++;
  }
}

class Backend implements PushBackend {
  bool enabled = true, failRegister = false;
  int registrations = 0, disables = 0;
  @override
  Future<bool> available() async => enabled;
  @override
  Future<int> version(String id) async => 1;
  @override
  Future<int> register(
    String id,
    int version,
    String token,
    String language,
  ) async {
    registrations++;
    if (failRegister) throw StateError('offline');
    return version + 1;
  }

  @override
  Future<int> disable(String id, int version) async {
    disables++;
    return version + 1;
  }

  @override
  Future<void> test(String id) async {}
}

void main() {
  late Store store;
  late Device device;
  late Backend backend;
  late NativePushController controller;
  String? actor;
  setUp(() {
    store = Store();
    device = Device();
    backend = Backend();
    actor = 'alice';
    controller = NativePushController(
      store: store,
      device: device,
      currentActor: () => actor,
      newId: () => 'opaque-installation',
    );
  });
  test(
    'status never prompts, creates token or persists an installation',
    () async {
      expect(await controller.status('alice', backend), false);
      expect(device.requests, 0);
      expect(device.tokens, 0);
      expect(store.record, isNull);
    },
  );
  test('unavailable service cannot prompt or create capability', () async {
    backend.enabled = false;
    await expectLater(
      controller.enable('alice', backend, 'en'),
      throwsStateError,
    );
    expect(device.requests, 0);
    expect(device.tokens, 0);
  });
  test('permission denial prevents registration and persistence', () async {
    device.granted = false;
    await expectLater(
      controller.enable('alice', backend, 'ar'),
      throwsStateError,
    );
    expect(device.tokens, 0);
    expect(backend.registrations, 0);
    expect(store.record, isNull);
  });
  test(
    'opt-in persists no provider capability; opt-out prevents queued refresh',
    () async {
      await controller.enable('alice', backend, 'en');
      expect(store.record!.optedIn, true);
      expect(store.record!.version, 2);
      await controller.disable('alice', backend);
      await controller.rotate('alice', backend, 'ar');
      expect(store.record!.optedIn, false);
      expect(backend.disables, 1);
      expect(backend.registrations, 1);
    },
  );
  test('failed registration revokes device capability', () async {
    backend.failRegister = true;
    await expectLater(
      controller.enable('alice', backend, 'en'),
      throwsStateError,
    );
    expect(device.removals, 2);
    expect(store.record!.optedIn, false);
  });
  test('old identity cannot delete new identity device on logout', () async {
    await controller.enable('alice', backend, 'en');
    actor = 'bob';
    final before = device.removals;
    await expectLater(controller.disable('alice', backend), throwsStateError);
    expect(device.removals, before);
    expect(backend.disables, 0);
  });
  test(
    'rotation requires stored opt-in and never requests permission',
    () async {
      await controller.rotate('alice', backend, 'en');
      expect(device.tokens, 0);
      await controller.enable('alice', backend, 'en');
      final prompts = device.requests;
      await controller.rotate('alice', backend, 'ar');
      expect(device.requests, prompts);
      expect(backend.registrations, 2);
    },
  );
}
