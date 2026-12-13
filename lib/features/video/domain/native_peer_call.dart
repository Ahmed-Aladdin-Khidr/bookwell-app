import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:bookwell_sdk/bookwell_sdk.dart';
import 'package:dio/dio.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import '../data/video_gateway.dart';

enum NativeCallPhase { acquiring, connecting, connected, ended, failed }

enum NativeCallFailure { device, signal, access, connection, timeout }

typedef NativeMediaReader = Future<MediaStream> Function(Map<String, dynamic>);
typedef NativePeerFactory =
    Future<RTCPeerConnection> Function(Map<String, dynamic>);

/// A single deliberate Join attempt. No media, persistence or logging on construction.
class NativePeerCall {
  NativePeerCall(
    this.gateway, {
    required this.onState,
    required this.onStreams,
    NativeMediaReader? media,
    NativePeerFactory? peer,
  }) : media = media ?? navigator.mediaDevices.getUserMedia,
       peerFactory = peer ?? ((config) => createPeerConnection(config));
  final NativeVideoGateway gateway;
  final void Function(NativeCallPhase, NativeCallFailure?) onState;
  final void Function(MediaStream?, MediaStream?) onStreams;
  final NativeMediaReader media;
  final NativePeerFactory peerFactory;
  final CancelToken _cancel = CancelToken();
  RTCPeerConnection? _peer;
  MediaStream? _local, _remote;
  VideoSession? _room;
  bool _closed = false,
      _started = false,
      _sentDescription = false,
      _receivedDescription = false;
  int _cursor = 0;
  Timer? _pollTimer, _watchdog, _connectTimer, _disconnectTimer;
  Future<void> _sendTail = Future.value();
  final _pendingIce = <String>[];

  Future<void> start(VideoSession room, {required bool audioOnly}) async {
    if (_started ||
        _closed ||
        room.state != VideoSessionStateEnum.admitted ||
        !room.canSignal) {
      throw StateError('video_join_unavailable');
    }
    gateway.checked(room);
    _started = true;
    _room = room;
    onState(NativeCallPhase.acquiring, null);
    try {
      final local = await media({'audio': true, 'video': !audioOnly});
      if (_closed) {
        await _release(local);
        return;
      }
      _local = local;
      onStreams(_local, _remote);
      final peer = await peerFactory({
        'iceServers': room.iceServers.map((s) => {'urls': s.urls}).toList(),
        'sdpSemantics': 'unified-plan',
      });
      if (_closed) {
        await peer.close();
        await peer.dispose();
        return;
      }
      _peer = peer;
      peer.onTrack = (event) {
        if (_closed || event.streams.isEmpty) return;
        _remote = event.streams.first;
        onStreams(_local, _remote);
      };
      peer.onIceCandidate = (candidate) {
        if (_closed ||
            candidate.candidate == null ||
            candidate.candidate!.isEmpty) {
          return;
        }
        final payload = jsonEncode(candidate.toMap());
        if (!_sentDescription) {
          if (_pendingIce.length >= 100) {
            unawaited(_fail(NativeCallFailure.signal));
            return;
          }
          _pendingIce.add(payload);
        } else {
          unawaited(
            _send(
              VideoSignalCreateKindEnum.ice,
              payload,
            ).catchError(_transportFailure),
          );
        }
      };
      peer.onConnectionState = (state) {
        if (_closed) return;
        if (state == RTCPeerConnectionState.RTCPeerConnectionStateConnected) {
          _connectTimer?.cancel();
          _disconnectTimer?.cancel();
          onState(NativeCallPhase.connected, null);
        } else if (state ==
            RTCPeerConnectionState.RTCPeerConnectionStateDisconnected) {
          _disconnectTimer?.cancel();
          _disconnectTimer = Timer(
            const Duration(seconds: 5),
            () => unawaited(_fail(NativeCallFailure.connection)),
          );
        } else if (state ==
            RTCPeerConnectionState.RTCPeerConnectionStateFailed) {
          unawaited(_fail(NativeCallFailure.connection));
        }
      };
      for (final track in local.getTracks()) {
        await peer.addTrack(track, local);
        if (_closed) return;
      }
      onState(NativeCallPhase.connecting, null);
      _connectTimer = Timer(
        const Duration(seconds: 30),
        () => unawaited(_fail(NativeCallFailure.timeout)),
      );
      _authorized();
      if (room.participant == VideoSessionParticipantEnum.clinician) {
        final offer = await peer.createOffer();
        if (_closed) return;
        await peer.setLocalDescription(offer);
        if (_closed) return;
        await _description(VideoSignalCreateKindEnum.offer, offer.sdp);
      }
      if (!_closed) unawaited(_poll());
    } catch (_) {
      if (!_closed) {
        await _fail(
          _local == null ? NativeCallFailure.device : NativeCallFailure.signal,
        );
      }
    }
  }

  void _authorized() {
    _watchdog?.cancel();
    _watchdog = Timer(
      const Duration(seconds: 15),
      () => unawaited(_fail(NativeCallFailure.access)),
    );
  }

  Future<void> _description(VideoSignalCreateKindEnum kind, String? sdp) async {
    if (sdp == null || sdp.isEmpty) {
      throw const FormatException('missing_video_description');
    }
    await _send(kind, sdp);
    if (_closed) return;
    _sentDescription = true;
    final queued = List<String>.of(_pendingIce);
    _pendingIce.clear();
    for (final payload in queued) {
      unawaited(
        _send(
          VideoSignalCreateKindEnum.ice,
          payload,
        ).catchError(_transportFailure),
      );
    }
  }

  Future<void> _send(VideoSignalCreateKindEnum kind, String payload) {
    final room = _room!;
    final input = VideoSignalCreate(
      clientId: newRequestId(),
      epoch: room.epoch,
      kind: kind,
      payload: payload,
    );
    _sendTail = _sendTail.then((_) async {
      if (_closed) return;
      for (var attempt = 0; attempt < 2; attempt++) {
        try {
          await gateway.send(room.sessionId, input, _cancel);
          return;
        } catch (error) {
          final code = error is DioException
              ? error.response?.statusCode
              : null;
          if (_closed ||
              attempt == 1 ||
              [400, 401, 403, 404, 409].contains(code) ||
              error is FormatException) {
            rethrow;
          }
          await Future.any([
            Future<void>.delayed(const Duration(milliseconds: 500)),
            _cancel.whenCancel.then((_) {}),
          ]);
          if (_closed) return;
        }
      }
    });
    return _sendTail;
  }

  Future<void> _poll() async {
    if (_closed) return;
    final room = _room!, peer = _peer!;
    try {
      final page = await gateway.signals(
        room.sessionId,
        room.epoch,
        _cursor,
        _cancel,
      );
      if (_closed) return;
      _authorized();
      for (final item in page.signals) {
        if (_closed) return;
        if (item.kind == VideoSignalKindEnum.ice) {
          if (!_receivedDescription) {
            throw const FormatException('early_video_ice');
          }
          final data = jsonDecode(item.payload) as Map<String, dynamic>;
          await peer.addCandidate(
            RTCIceCandidate(
              data['candidate'] as String?,
              data['sdpMid'] as String?,
              data['sdpMLineIndex'] as int?,
            ),
          );
        } else {
          final expected =
              room.participant == VideoSessionParticipantEnum.clinician
              ? VideoSignalKindEnum.answer
              : VideoSignalKindEnum.offer;
          if (item.kind != expected || _receivedDescription) {
            throw const FormatException('unexpected_video_description');
          }
          await peer.setRemoteDescription(
            RTCSessionDescription(item.payload, item.kind.value),
          );
          if (_closed) return;
          _receivedDescription = true;
          if (item.kind == VideoSignalKindEnum.offer) {
            final answer = await peer.createAnswer();
            if (_closed) return;
            await peer.setLocalDescription(answer);
            if (_closed) return;
            await _description(VideoSignalCreateKindEnum.answer, answer.sdp);
          }
        }
        if (_closed) return;
        _cursor = item.id;
      }
    } catch (error) {
      if (_closed) return;
      final code = error is DioException ? error.response?.statusCode : null;
      if (error is FormatException ||
          [400, 401, 403, 404, 409].contains(code)) {
        await _transportFailure(error);
        return;
      }
      // Transient transport errors retry only until the authorization watchdog fires.
    }
    if (!_closed) {
      _pollTimer = Timer(const Duration(seconds: 3), () => unawaited(_poll()));
    }
  }

  Future<void> _transportFailure(Object error) async {
    if (_closed) return;
    final code = error is DioException ? error.response?.statusCode : null;
    if (code == 409) {
      await stop();
      return;
    }
    await _fail(
      [401, 403, 404].contains(code)
          ? NativeCallFailure.access
          : NativeCallFailure.signal,
    );
  }

  Future<void> _fail(NativeCallFailure reason) =>
      _close(NativeCallPhase.failed, reason);
  Future<void> stop() => _close(NativeCallPhase.ended, null);
  Future<void> _close(NativeCallPhase phase, NativeCallFailure? reason) async {
    if (_closed) return;
    _closed = true;
    _cancel.cancel('video_closed');
    _pollTimer?.cancel();
    _watchdog?.cancel();
    _connectTimer?.cancel();
    _disconnectTimer?.cancel();
    _pendingIce.clear();
    final local = _local, remote = _remote, peer = _peer;
    _local = null;
    _remote = null;
    _peer = null;
    onStreams(null, null);
    // Notify synchronously after preventing further callbacks; release best-effort.
    onState(phase, reason);
    await Future.wait([
      if (local != null) _release(local),
      if (remote != null && !identical(remote, local)) _release(remote),
    ]);
    if (peer != null) {
      try {
        await peer.close();
      } catch (_) {}
      try {
        await peer.dispose();
      } catch (_) {}
    }
  }

  static Future<void> _release(MediaStream stream) async {
    for (final track in stream.getTracks()) {
      try {
        await track.stop();
      } catch (_) {}
    }
    try {
      await stream.dispose();
    } catch (_) {}
  }

  void mute(bool muted) {
    for (final track in _local?.getAudioTracks() ?? <MediaStreamTrack>[]) {
      track.enabled = !muted;
    }
  }

  void pauseCamera(bool paused) {
    for (final track in _local?.getVideoTracks() ?? <MediaStreamTrack>[]) {
      track.enabled = !paused;
    }
  }

  static String newRequestId() {
    final random = Random.secure(), bytes = List<int>.generate(16, (_) => 0);
    for (var i = 0; i < bytes.length; i++) {
      bytes[i] = random.nextInt(256);
    }
    bytes[6] = (bytes[6] & 15) | 64;
    bytes[8] = (bytes[8] & 63) | 128;
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
  }
}
