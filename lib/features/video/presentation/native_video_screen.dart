import 'dart:async';
import 'package:bookwell_sdk/bookwell_sdk.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import '../../../core/analytics/native_usage_provider.dart';
import '../../../core/analytics/native_usage_actions.dart';
import '../../../core/branding/bookwell_brand.dart';
import '../../../core/i18n/app_language.dart';
import '../../../core/polling/native_foreground_poller.dart';
import '../../auth/data/auth_providers.dart';
import '../data/video_gateway.dart';
import '../data/video_providers.dart';
import '../domain/native_peer_call.dart';

/// Native platform boundaries are injectable for consent/lifecycle widget tests.
typedef NativeCallFactory =
    NativePeerCall Function(
      NativeVideoGateway gateway, {
      required void Function(NativeCallPhase, NativeCallFailure?) onState,
      required void Function(MediaStream?, MediaStream?) onStreams,
    });

class NativeVideoScreen extends ConsumerStatefulWidget {
  const NativeVideoScreen({
    required this.uid,
    required this.appointmentId,
    this.clinicId,
    this.callFactory,
    this.rendererFactory,
    super.key,
  });
  final String uid, appointmentId;
  final int? clinicId;
  final NativeCallFactory? callFactory;
  final RTCVideoRenderer Function()? rendererFactory;
  @override
  ConsumerState<NativeVideoScreen> createState() => _NativeVideoScreenState();
}

class _NativeVideoScreenState extends ConsumerState<NativeVideoScreen>
    with WidgetsBindingObserver {
  late final NativeForegroundPoller<VideoSession?> _poller;
  late final NativeVideoGateway _gateway;
  NativePeerCall? _call;
  VideoSession? _joined;
  RTCVideoRenderer? _local, _remote;
  NativeCallPhase? _phase;
  NativeCallFailure? _failure;
  bool _disposed = false;
  bool _busy = false,
      _denied = false,
      _muted = false,
      _cameraPaused = false,
      _audioOnly = false;
  String? _error;
  CancelToken? _write;
  bool get _foreground =>
      WidgetsBinding.instance.lifecycleState == null ||
      WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
  bool get ar => ref.read(appLanguageProvider) == 'ar';
  String t(String en, String arabic) => ar ? arabic : en;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _gateway = ref.read(
      nativeVideoGatewayProvider(
        widget.uid,
        widget.appointmentId,
        widget.clinicId,
      ),
    );
    _poller = ref.read(
      nativeVideoRoomProvider(
        widget.uid,
        widget.appointmentId,
        widget.clinicId,
      ),
    );
    _poller.addListener(_roomChanged);
    ref.listenManual(authIdentityProvider, (_, next) {
      if (next.isLoading) return;
      final user = next.asData?.value;
      if (user?.uid != widget.uid || user?.verified != true) {
        _denied = true;
        _write?.cancel('identity_changed');
        unawaited(_stop(end: false));
        if (mounted) setState(() {});
      }
    });
  }

  void _roomChanged() {
    final state = _poller.value, room = _poller.value.data;
    if (state.failure == PollingFailure.denied ||
        state.failure == PollingFailure.unavailable) {
      _denied = true;
      _write?.cancel('access_changed');
      unawaited(_stop(end: false));
    } else if (_joined != null &&
        room != null &&
        (room.epoch != _joined!.epoch ||
            room.state != VideoSessionStateEnum.admitted ||
            !room.canSignal)) {
      unawaited(_stop(end: false));
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      _write?.cancel('video_background');
      unawaited(_stop(end: true));
    }
  }

  Future<void> _stop({required bool end}) async {
    final call = _call, room = _joined;
    _call = null;
    _joined = null;
    final local = _local, remote = _remote;
    _local = null;
    _remote = null;
    if (call != null) await call.stop();
    if (local != null) await local.dispose();
    if (remote != null) await remote.dispose();
    if (end && room != null && !_denied) {
      try {
        await _gateway.end(room.sessionId, room.epoch, CancelToken());
      } catch (_) {}
      if (mounted && !_disposed) _poller.refreshAfterChange();
    }
  }

  Future<bool> _confirm(String title, String detail) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: Text(detail),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(t('Go back', 'رجوع')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(t('Confirm', 'تأكيد')),
            ),
          ],
        ),
      ) ??
      false;
  Future<void> _action(
    UsageEventActionEnum action,
    String title,
    Future<void> Function(CancelToken) operation,
  ) async {
    if (_busy || _denied) return;
    final finish = ref
        .read(nativeUsageProvider)
        .asData
        ?.value
        .start(UsageEventScreenEnum.video, action);
    if (!await _confirm(
      title,
      t(
        'Continue with this consultation action?',
        'هل تريد متابعة هذا الإجراء للاستشارة؟',
      ),
    )) {
      finish?.call(UsageEventOutcomeEnum.cancelled);
      return;
    }
    if (!mounted || _disposed || _denied || !_foreground) {
      finish?.call(UsageEventOutcomeEnum.cancelled);
      return;
    }
    final cancel = CancelToken();
    _write = cancel;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await operation(cancel);
      finish?.call(
        cancel.isCancelled
            ? UsageEventOutcomeEnum.cancelled
            : UsageEventOutcomeEnum.success,
      );
      if (mounted && !cancel.isCancelled) _poller.refreshAfterChange();
    } catch (error) {
      finish?.call(nativeOutcome(error));
      if (error is DioException &&
          [401, 403, 404].contains(error.response?.statusCode)) {
        _denied = true;
        await _stop(end: false);
      }
      if (mounted && !cancel.isCancelled) {
        setState(() {
          _error = t(
            'Unable to complete this action. Try again.',
            'تعذر إكمال الإجراء. حاول مرة أخرى.',
          );
        });
      }
    } finally {
      if (identical(_write, cancel)) _write = null;
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  Future<void> _join(VideoSession room, bool audioOnly) async {
    if (_busy || _denied || _call != null) return;
    final finish = ref
        .read(nativeUsageProvider)
        .asData
        ?.value
        .start(UsageEventScreenEnum.video, UsageEventActionEnum.joinVideo);
    if (!await _confirm(
      t('Join consultation', 'انضم للاستشارة'),
      t(
        'Your microphone will be used. Camera is optional. Media stops when you leave the app.',
        'سيُستخدم الميكروفون. الكاميرا اختيارية. تتوقف الوسائط عند مغادرة التطبيق.',
      ),
    )) {
      finish?.call(UsageEventOutcomeEnum.cancelled);
      return;
    }
    if (!mounted || _disposed || _denied || !_foreground) {
      finish?.call(UsageEventOutcomeEnum.cancelled);
      return;
    }
    setState(() {
      _busy = true;
      _audioOnly = audioOnly;
      _error = null;
    });
    final renderer = widget.rendererFactory ?? RTCVideoRenderer.new;
    final local = renderer(), remote = renderer();
    var installed = false;
    try {
      await local.initialize();
      await remote.initialize();
      if (!mounted || _disposed || _denied || !_foreground) {
        await local.dispose();
        await remote.dispose();
        finish?.call(UsageEventOutcomeEnum.cancelled);
        return;
      }
      final usage = ref.read(nativeUsageProvider).asData?.value;
      final usageEpoch = usage?.epoch;
      final usageAllowed = usage?.enabled == true;
      var connectionReported = false;
      _local = local;
      _remote = remote;
      installed = true;
      _joined = room;
      final createCall = widget.callFactory ?? NativePeerCall.new;
      final call = createCall(
        _gateway,
        onState: (phase, failure) {
          if (!connectionReported &&
              (phase == NativeCallPhase.connected ||
                  phase == NativeCallPhase.failed)) {
            connectionReported = true;
            if (usageAllowed && usage?.epoch == usageEpoch) {
              usage?.track(
                UsageEventEventEnum.videoConnection,
                UsageEventScreenEnum.video,
                outcome: phase == NativeCallPhase.connected
                    ? UsageEventOutcomeEnum.success
                    : UsageEventOutcomeEnum.unavailable,
              );
            }
          }
          if (!mounted || _disposed) return;
          setState(() {
            _phase = phase;
            _failure = failure;
          });
        },
        onStreams: (a, b) {
          local.srcObject = a;
          remote.srcObject = b;
          if (mounted && !_disposed) setState(() {});
        },
      );
      _call = call;
      await call.start(room, audioOnly: audioOnly);
      finish?.call(
        _phase == NativeCallPhase.failed
            ? UsageEventOutcomeEnum.unavailable
            : UsageEventOutcomeEnum.success,
      );
    } catch (_) {
      finish?.call(UsageEventOutcomeEnum.unavailable);
      if (!installed) {
        try {
          await local.dispose();
        } catch (_) {}
        try {
          await remote.dispose();
        } catch (_) {}
      }
      await _stop(end: true);
      if (mounted) {
        setState(() {
          _error = t(
            'Media could not start. Check device permissions.',
            'تعذر تشغيل الوسائط. تحقق من أذونات الجهاز.',
          );
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  void _control(UsageEventActionEnum action, VoidCallback change) {
    if (_call == null || _denied || !_foreground) return;
    final finish = startNativeAction(ref, UsageEventScreenEnum.video, action);
    try {
      change();
      finish(UsageEventOutcomeEnum.success);
    } catch (_) {
      finish(UsageEventOutcomeEnum.unknown);
      if (mounted && !_disposed) {
        setState(() {
          _error = t(
            'This control could not be changed. Try again.',
            'تعذر تغيير هذا الإعداد. حاول مرة أخرى.',
          );
        });
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    WidgetsBinding.instance.removeObserver(this);
    _poller.removeListener(_roomChanged);
    _write?.cancel('video_left');
    unawaited(_stop(end: true));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(appLanguageProvider);
    ref.watch(nativeUsageProvider);
    final identity = ref.watch(authIdentityProvider);
    final identityReady =
        identity.asData?.value?.uid == widget.uid &&
        identity.asData?.value?.verified == true;
    ref.watch(
      nativeVideoRoomProvider(
        widget.uid,
        widget.appointmentId,
        widget.clinicId,
      ),
    );
    return Directionality(
      textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        appBar: AppBar(title: const BookwellBrand()),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: ValueListenableBuilder(
                valueListenable: _poller,
                builder: (context, state, _) {
                  final room = state.data,
                      active =
                          _call != null &&
                          _phase != NativeCallPhase.ended &&
                          _phase != NativeCallPhase.failed;
                  return ListView(
                    padding: const EdgeInsets.all(24),
                    children: [
                      Text(
                        t('Your consultation', 'استشارتك'),
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 16),
                      if (_denied || !identityReady)
                        Text(
                          t(
                            'Your access changed. Sign in again.',
                            'تغيّر وصولك. سجّل الدخول مجددًا.',
                          ),
                        )
                      else ...[
                        Text(
                          t(
                            'Join when you are ready. Nothing is recorded.',
                            'انضم عندما تكون مستعدًا. لا تُسجَّل الاستشارة.',
                          ),
                        ),
                        if (state.busy) const LinearProgressIndicator(),
                        if (_error != null) Text(_error!),
                        if (state.failure != null)
                          OutlinedButton(
                            onPressed: _poller.refresh,
                            child: Text(t('Try again', 'حاول مرة أخرى')),
                          ),
                        if (room == null &&
                            state.failure == null &&
                            !state.busy &&
                            widget.clinicId == null)
                          FilledButton(
                            onPressed: _busy
                                ? null
                                : () => _action(
                                    UsageEventActionEnum.requestVideo,
                                    t('Request consultation', 'اطلب الاستشارة'),
                                    (cancel) async {
                                      await _gateway.request(
                                        NativePeerCall.newRequestId(),
                                        cancel,
                                      );
                                    },
                                  ),
                            child: Text(
                              t('Request consultation', 'اطلب الاستشارة'),
                            ),
                          ),
                        if (room?.state == VideoSessionStateEnum.waiting)
                          Text(
                            t(
                              'Waiting for the clinician to admit you.',
                              'بانتظار موافقة المختص على الانضمام.',
                            ),
                          ),
                        if (room?.canAdmit == true)
                          FilledButton(
                            onPressed: _busy
                                ? null
                                : () => _action(
                                    UsageEventActionEnum.admitVideo,
                                    t('Admit patient', 'اسمح بانضمام المريض'),
                                    (cancel) async {
                                      await _gateway.admit(
                                        room!.epoch,
                                        NativePeerCall.newRequestId(),
                                        cancel,
                                      );
                                    },
                                  ),
                            child: Text(
                              t('Admit patient', 'اسمح بانضمام المريض'),
                            ),
                          ),
                        if (room?.canSignal == true &&
                            !active &&
                            _call == null) ...[
                          FilledButton(
                            onPressed: _busy ? null : () => _join(room!, true),
                            child: Text(t('Join with audio', 'انضم بالصوت')),
                          ),
                          OutlinedButton(
                            onPressed: _busy ? null : () => _join(room!, false),
                            child: Text(
                              t('Join with camera', 'انضم بالكاميرا'),
                            ),
                          ),
                        ],
                        if (_phase != null)
                          Semantics(
                            liveRegion: true,
                            child: Text(
                              _phase == NativeCallPhase.connected
                                  ? t('Connected', 'متصل')
                                  : _phase == NativeCallPhase.failed
                                  ? t(
                                      'Connection stopped. Check your access or network.',
                                      'توقف الاتصال. تحقق من الوصول أو الشبكة.',
                                    )
                                  : _phase == NativeCallPhase.ended
                                  ? t('Call ended', 'انتهى الاتصال')
                                  : t('Connecting…', 'جارٍ الاتصال…'),
                            ),
                          ),
                        if (_failure == NativeCallFailure.access)
                          Text(
                            t(
                              'Your consultation access changed.',
                              'تغيّر وصولك للاستشارة.',
                            ),
                          ),
                        if (active) ...[
                          const SizedBox(height: 16),
                          SizedBox(
                            height: 220,
                            child: _remote?.srcObject == null
                                ? const Center(
                                    child: Icon(Icons.person_outline, size: 64),
                                  )
                                : RTCVideoView(
                                    _remote!,
                                    objectFit: RTCVideoViewObjectFit
                                        .RTCVideoViewObjectFitContain,
                                  ),
                          ),
                          if (!_audioOnly && _local != null)
                            SizedBox(
                              height: 120,
                              child: RTCVideoView(_local!, mirror: true),
                            ),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              OutlinedButton(
                                onPressed: () {
                                  _control(
                                    _muted
                                        ? UsageEventActionEnum.unmuteMicrophone
                                        : UsageEventActionEnum.muteMicrophone,
                                    () {
                                      _call!.mute(!_muted);
                                      setState(() {
                                        _muted = !_muted;
                                      });
                                    },
                                  );
                                },
                                child: Text(
                                  _muted
                                      ? t('Unmute', 'تشغيل الميكروفون')
                                      : t('Mute', 'كتم الصوت'),
                                ),
                              ),
                              if (!_audioOnly)
                                OutlinedButton(
                                  onPressed: () {
                                    _control(
                                      _cameraPaused
                                          ? UsageEventActionEnum.resumeCamera
                                          : UsageEventActionEnum.pauseCamera,
                                      () {
                                        _call!.pauseCamera(!_cameraPaused);
                                        setState(() {
                                          _cameraPaused = !_cameraPaused;
                                        });
                                      },
                                    );
                                  },
                                  child: Text(
                                    _cameraPaused
                                        ? t('Resume camera', 'تشغيل الكاميرا')
                                        : t('Pause camera', 'إيقاف الكاميرا'),
                                  ),
                                ),
                            ],
                          ),
                        ],
                        if (room != null &&
                            (room.state == VideoSessionStateEnum.waiting ||
                                room.state == VideoSessionStateEnum.admitted))
                          FilledButton(
                            onPressed: _busy
                                ? null
                                : () => _action(
                                    UsageEventActionEnum.leaveVideo,
                                    t('End consultation', 'إنهاء الاستشارة'),
                                    (cancel) async {
                                      await _stop(end: false);
                                      await _gateway.end(
                                        room.sessionId,
                                        room.epoch,
                                        cancel,
                                      );
                                    },
                                  ),
                            child: Text(
                              t('End consultation', 'إنهاء الاستشارة'),
                            ),
                          ),
                        if (room?.state == VideoSessionStateEnum.ended ||
                            room?.state == VideoSessionStateEnum.expired)
                          Text(
                            t(
                              'This consultation has ended.',
                              'انتهت هذه الاستشارة.',
                            ),
                          ),
                        const SizedBox(height: 16),
                        Text(
                          t(
                            'Some networks may prevent a direct connection.',
                            'قد تمنع بعض الشبكات الاتصال المباشر.',
                          ),
                        ),
                      ],
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}
