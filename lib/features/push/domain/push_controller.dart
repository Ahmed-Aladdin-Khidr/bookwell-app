import 'dart:async';

class PushRecord {
  const PushRecord(this.actor, this.id, this.version, this.optedIn);
  final String actor, id;
  final int version;
  final bool optedIn;
}

abstract interface class PushStore {
  Future<PushRecord?> read();
  Future<void> write(PushRecord value);
}

abstract interface class PushDevice {
  bool get supported;
  Future<bool> permission({bool request = false});
  Future<String> token();
  Future<void> removeToken();
}

abstract interface class PushBackend {
  Future<bool> available();
  Future<int> version(String id);
  Future<int> register(String id, int version, String token, String language);
  Future<int> disable(String id, int version);
  Future<void> test(String id);
}

/// One coordinator per process serializes token rotation, opt-out and logout.
/// No provider token is persisted; the store contains only opaque identifiers.
class NativePushController {
  NativePushController({
    required this.store,
    required this.device,
    required this.currentActor,
    required this.newId,
  });
  final PushStore store;
  final PushDevice device;
  final String? Function() currentActor;
  final String Function() newId;
  Future<void> _tail = Future.value();
  Future<T> _serial<T>(Future<T> Function() action) {
    final result = _tail.then((_) => action());
    _tail = result.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return result;
  }

  void _check(String actor) {
    if (currentActor() != actor) throw StateError('identity_changed');
  }

  Future<bool> status(String actor, PushBackend api) async {
    _check(actor);
    if (!device.supported || !await api.available()) return false;
    _check(actor);
    final record = await store.read();
    return record?.actor == actor &&
        record!.optedIn &&
        await device.permission();
  }

  Future<void> enable(String actor, PushBackend api, String language) =>
      _serial(() async {
        _check(actor);
        if (!device.supported || !await api.available()) {
          throw StateError('push_unavailable');
        }
        _check(actor);
        if (!await device.permission(request: true)) {
          throw StateError('push_permission_denied');
        }
        _check(actor);
        var record = await store.read();
        if (record?.actor != actor) {
          await device.removeToken();
          _check(actor);
          record = PushRecord(actor, newId(), 0, false);
          await store.write(record);
        }
        final version = await api.version(record!.id);
        _check(actor);
        final token = await device.token();
        try {
          _check(actor);
          final next = await api.register(record.id, version, token, language);
          _check(actor);
          await store.write(PushRecord(actor, record.id, next, true));
        } catch (_) {
          // A failed opt-in must not leave an active OS capability behind.
          await device.removeToken();
          rethrow;
        }
      });
  Future<void> rotate(String actor, PushBackend api, String language) async {
    final record = await store.read();
    if (record?.actor != actor || !record!.optedIn) return;
    if (!await device.permission()) return;
    // Existing consent only; never prompt from a token-refresh callback.
    await _serial(() async {
      _check(actor);
      final current = await store.read();
      if (current?.actor != actor || !current!.optedIn) return;
      final version = await api.version(current.id);
      final token = await device.token();
      _check(actor);
      final next = await api.register(current.id, version, token, language);
      _check(actor);
      await store.write(PushRecord(actor, current.id, next, true));
    });
  }

  Future<void> disable(String actor, PushBackend api) => _serial(() async {
    _check(actor);
    final record = await store.read();
    if (record?.actor != actor) return;
    // Persist withdrawal first so a queued refresh cannot resurrect consent.
    await store.write(PushRecord(actor, record!.id, record.version, false));
    try {
      await device.removeToken();
    } catch (_) {
      /* Still revoke server. */
    }
    _check(actor);
    final version = await api.version(record.id);
    final next = await api.disable(record.id, version);
    _check(actor);
    await store.write(PushRecord(actor, record.id, next, false));
  });
  Future<void> test(String actor, PushBackend api) => _serial(() async {
    _check(actor);
    final record = await store.read();
    if (record?.actor != actor || !record!.optedIn) {
      throw StateError('push_not_enabled');
    }
    await api.test(record.id);
  });
}
