import 'dart:async';
import 'dart:math';
import 'package:bookwell_sdk/bookwell_sdk.dart';

abstract interface class UsagePreferences {
  Future<bool> readEnabled();
  Future<bool> writeEnabled(bool enabled);
}

/// Fixed shared-contract categories only. No account, route, input or error arguments.
class NativeUsage {
  NativeUsage({
    required this.preferences,
    required this.send,
    required this.platform,
    required this.language,
    required this.device,
    DateTime Function()? clock,
    String Function()? uuid,
  }) : _clock = clock ?? DateTime.now,
       _uuid = uuid ?? randomUsageId {
    if (platform != UsageEventPlatformEnum.android &&
        platform != UsageEventPlatformEnum.ios) {
      throw ArgumentError('native_platform_required');
    }
  }
  final UsagePreferences preferences;
  final Future<void> Function(UsageBatch) send;
  final UsageEventPlatformEnum platform;
  final UsageEventLanguageEnum Function() language;
  final UsageEventDeviceEnum Function() device;
  final DateTime Function() _clock;
  final String Function() _uuid;
  final _events = <UsageEvent>[];
  final _active = <void Function()>{};
  Timer? _timer;
  DateTime? _lastEvent;
  String? _session;
  bool _enabled = false, _disposed = false, _sending = false;
  int _epoch = 0;
  UsageEventScreenEnum? _screen;
  UsageEventActionEnum? _screenAction;
  bool get enabled => _enabled && !_disposed;
  int get epoch => _epoch;
  Future<void> initialize() async {
    try {
      final value = await preferences.readEnabled();
      if (!_disposed) _enabled = value;
    } catch (_) {
      _enabled = false;
    }
  }

  Future<bool> setEnabled(bool value) async {
    if (!value) {
      _enabled = false;
      clear();
    }
    try {
      final saved = await preferences.writeEnabled(value);
      if (!saved || _disposed) {
        _enabled = false;
        clear();
        return false;
      }
      _enabled = value;
      return true;
    } catch (_) {
      _enabled = false;
      clear();
      return false;
    }
  }

  void view(UsageEventScreenEnum screen, {UsageEventActionEnum? action}) {
    if (!enabled) return;
    if (_screen == screen && _screenAction == action) return;
    _screen = screen;
    _screenAction = action;
    track(UsageEventEventEnum.screenView, screen, action: action);
  }

  void track(
    UsageEventEventEnum event,
    UsageEventScreenEnum screen, {
    UsageEventActionEnum? action,
    UsageEventOutcomeEnum outcome = UsageEventOutcomeEnum.none,
    int duration = 0,
    int? step,
  }) {
    if (!enabled || (step != null && (step < 1 || step > 12))) return;
    try {
      final now = _clock();
      if (_session == null ||
          _lastEvent == null ||
          now.difference(_lastEvent!) >= const Duration(minutes: 30)) {
        _session = _uuid();
      }
      final entry = UsageEvent(
        id: _uuid(),
        session: _session!,
        event: event,
        screen: screen,
        outcome: outcome,
        duration: duration.clamp(0, 300000),
        platform: platform,
        device: device(),
        language: language(),
        mode: UsageEventModeEnum.native_,
        action: action,
        step: step,
      );
      _lastEvent = now;
      if (_events.length < 20) _events.add(entry);
      if (_events.length >= 20) {
        unawaited(flush());
      } else {
        _schedule();
      }
    } catch (_) {
      /* telemetry never blocks clinic or account interactions */
    }
  }

  void Function(UsageEventOutcomeEnum) start(
    UsageEventScreenEnum screen,
    UsageEventActionEnum action,
  ) {
    if (!enabled) return (_) {};
    final began = _clock(), epoch = _epoch;
    var finished = false;
    track(UsageEventEventEnum.actionAttempt, screen, action: action);
    late final void Function() abandon;
    void finish(UsageEventOutcomeEnum outcome, {bool abandoned = false}) {
      if (finished) return;
      finished = true;
      _active.remove(abandon);
      if (epoch != _epoch) return;
      track(
        abandoned
            ? UsageEventEventEnum.flowAbandon
            : outcome == UsageEventOutcomeEnum.success
            ? UsageEventEventEnum.actionSuccess
            : UsageEventEventEnum.actionFailure,
        screen,
        action: action,
        outcome: outcome,
        duration: _clock().difference(began).inMilliseconds,
      );
    }

    abandon = () => finish(UsageEventOutcomeEnum.cancelled, abandoned: true);
    _active.add(abandon);
    return (outcome) => finish(outcome);
  }

  void abandonPending() {
    for (final abandon in [..._active]) {
      abandon();
    }
  }

  Future<void> flush() async {
    if (_sending || _disposed) return;
    if (!enabled) {
      clear();
      return;
    }
    if (_events.isEmpty) return;
    _timer?.cancel();
    _timer = null;
    final events = List<UsageEvent>.of(_events);
    _events.clear();
    _sending = true;
    try {
      await send(UsageBatch(events: events));
    } catch (_) {
      /* no payload logging, persistent queue or automatic retry */
    } finally {
      _sending = false;
      if (enabled && _events.isNotEmpty) _schedule();
    }
  }

  void _schedule() {
    if (_timer != null || _disposed) return;
    _timer = Timer(const Duration(seconds: 2), () {
      _timer = null;
      unawaited(flush());
    });
  }

  void clear() {
    _epoch++;
    _active.clear();
    _events.clear();
    _session = null;
    _lastEvent = null;
    _screen = null;
    _screenAction = null;
    _timer?.cancel();
    _timer = null;
  }

  void dispose() {
    _disposed = true;
    _enabled = false;
    _active.clear();
    clear();
  }
}

String randomUsageId() {
  final random = Random.secure(),
      bytes = List.generate(16, (_) => random.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  final value = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  return '${value.substring(0, 8)}-${value.substring(8, 12)}-${value.substring(12, 16)}-${value.substring(16, 20)}-${value.substring(20)}';
}
