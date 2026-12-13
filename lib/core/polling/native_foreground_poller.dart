import 'dart:async';
import 'package:bookwell_sdk/bookwell_sdk.dart';
import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import '../analytics/native_usage_actions.dart';

enum PollingFailure { error, stale, denied, unavailable }

@immutable
class NativePollingSnapshot<T> {
  const NativePollingSnapshot({this.data, this.busy = false, this.failure});
  final T? data;
  final bool busy;
  final PollingFailure? failure;
}

/// Memory-only polling. Widget lifecycle, identity scopes and cancellation own its lifetime.
class NativeForegroundPoller<T> extends ValueNotifier<NativePollingSnapshot<T>>
    with WidgetsBindingObserver {
  NativeForegroundPoller({
    required this.load,
    required this.begin,
    bool Function(T)? terminal,
    bool? foreground,
    this.interval = const Duration(seconds: 15),
  }) : terminal = terminal ?? ((_) => false),
       _foreground =
           foreground ??
           (WidgetsBinding.instance.lifecycleState == null ||
               WidgetsBinding.instance.lifecycleState ==
                   AppLifecycleState.resumed),
       super(NativePollingSnapshot<T>());
  final Duration interval;
  final Future<T> Function(CancelToken) load;
  final void Function(UsageEventOutcomeEnum) Function(bool refresh) begin;
  final bool Function(T) terminal;
  bool _foreground, _active = false, _denied = false, _stopped = false;
  int _sequence = 0, _failures = 0;
  Timer? _timer;
  CancelToken? _cancel;
  void Function(UsageEventOutcomeEnum)? _finish;
  void start() {
    if (_active) return;
    _active = true;
    WidgetsBinding.instance.addObserver(this);
    if (_foreground) unawaited(_next(false));
  }

  void refresh() {
    if (_active && _foreground && !_denied && !value.busy) {
      _stopped = false;
      unawaited(_next(true));
    }
  }

  void blockAccess() {
    if (!_active) return;
    _denied = true;
    _stopped = true;
    _sequence++;
    _timer?.cancel();
    _cancel?.cancel('queue_access_changed');
    _finish?.call(UsageEventOutcomeEnum.cancelled);
    value = NativePollingSnapshot(failure: PollingFailure.denied);
  }

  /// A confirmed write invalidates a potentially older in-flight read.
  void refreshAfterChange() {
    if (!_active || _denied) return;
    _timer?.cancel();
    _sequence++;
    _cancel?.cancel('queue_changed');
    _finish?.call(UsageEventOutcomeEnum.cancelled);
    value = NativePollingSnapshot(
      data: value.data,
      failure: value.data == null ? null : PollingFailure.stale,
    );
    if (_foreground) unawaited(_next(true));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_active) return;
    final visible = state == AppLifecycleState.resumed;
    if (_foreground == visible) return;
    _foreground = visible;
    if (!visible) {
      _timer?.cancel();
      _sequence++;
      _cancel?.cancel('queue_background');
      _finish?.call(UsageEventOutcomeEnum.cancelled);
      _cancel = null;
      value = NativePollingSnapshot(
        data: value.data,
        failure: value.data == null ? value.failure : PollingFailure.stale,
      );
    } else if (!_denied && !(value.data != null && terminal(value.data as T))) {
      unawaited(_next(value.data != null));
    }
  }

  Future<void> _next(bool refresh) async {
    if (!_active || !_foreground || _denied || value.busy) return;
    _timer?.cancel();
    final sequence = ++_sequence,
        cancel = CancelToken(),
        complete = begin(refresh);
    var finished = false;
    void finish(UsageEventOutcomeEnum outcome) {
      if (finished) return;
      finished = true;
      complete(outcome);
    }

    _cancel = cancel;
    _finish = finish;
    value = NativePollingSnapshot(
      data: value.data,
      busy: true,
      failure: value.failure,
    );
    bool current() => _active && _sequence == sequence && !cancel.isCancelled;
    try {
      final result = await load(cancel);
      finish(
        cancel.isCancelled
            ? UsageEventOutcomeEnum.cancelled
            : UsageEventOutcomeEnum.success,
      );
      if (!current()) return;
      _failures = 0;
      _stopped = false;
      value = NativePollingSnapshot(data: result, busy: true);
    } catch (error) {
      finish(
        cancel.isCancelled
            ? UsageEventOutcomeEnum.cancelled
            : nativeOutcome(error),
      );
      if (!current()) return;
      final status = error is DioException ? error.response?.statusCode : null;
      if (status == 401 || status == 403) {
        _denied = true;
        _stopped = true;
        value = NativePollingSnapshot(
          busy: true,
          failure: PollingFailure.denied,
        );
      } else if (status == 404) {
        _stopped = true;
        value = NativePollingSnapshot(
          busy: true,
          failure: PollingFailure.unavailable,
        );
      } else {
        _failures = (_failures + 1).clamp(1, 3);
        value = NativePollingSnapshot(
          data: value.data,
          busy: true,
          failure: value.data == null
              ? PollingFailure.error
              : PollingFailure.stale,
        );
      }
    } finally {
      if (current()) {
        _cancel = null;
        _finish = null;
        value = NativePollingSnapshot(data: value.data, failure: value.failure);
        if (_foreground &&
            !_stopped &&
            !(value.data != null && terminal(value.data as T))) {
          _timer = Timer(
            Duration(
              milliseconds: (interval.inMilliseconds * (1 << _failures)).clamp(
                1000,
                120000,
              ),
            ),
            () => unawaited(_next(true)),
          );
        }
      }
    }
  }

  @override
  void dispose() {
    _active = false;
    _sequence++;
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _cancel?.cancel('queue_disposed');
    _finish?.call(UsageEventOutcomeEnum.cancelled);
    super.dispose();
  }
}
