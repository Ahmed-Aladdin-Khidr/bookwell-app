import 'dart:async';
import 'package:bookwell/features/video/data/video_gateway.dart';
import 'package:bookwell/features/video/domain/native_peer_call.dart';
import 'package:bookwell_sdk/bookwell_sdk.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'native_video_gateway_test.dart' show room;

class TestTrack implements MediaStreamTrack {
  int stops = 0;
  @override
  bool enabled = true;
  @override
  Future<void> stop() async {
    stops++;
  }

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class TestStream implements MediaStream {
  final track = TestTrack();
  int disposals = 0;
  @override
  List<MediaStreamTrack> getTracks() => [track];
  @override
  List<MediaStreamTrack> getAudioTracks() => [track];
  @override
  List<MediaStreamTrack> getVideoTracks() => [];
  @override
  Future<void> dispose() async {
    disposals++;
  }

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class TestSender implements RTCRtpSender {
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class TestPeer implements RTCPeerConnection {
  @override
  Function(RTCTrackEvent)? onTrack;
  @override
  Function(RTCIceCandidate)? onIceCandidate;
  @override
  Function(RTCPeerConnectionState)? onConnectionState;
  int closed = 0, disposed = 0;
  @override
  Future<RTCRtpSender> addTrack(
    MediaStreamTrack track, [
    MediaStream? stream,
  ]) async => TestSender();
  @override
  Future<RTCSessionDescription> createOffer([
    Map<String, dynamic>? constraints,
  ]) async => RTCSessionDescription('synthetic-offer', 'offer');
  @override
  Future<void> setLocalDescription(RTCSessionDescription description) async {
    onIceCandidate?.call(RTCIceCandidate('synthetic-ice', '0', 0));
  }

  @override
  Future<void> close() async {
    closed++;
  }

  @override
  Future<void> dispose() async {
    disposed++;
  }

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class TestGateway extends NativeVideoGateway {
  TestGateway()
    : super(
        BookwellSdk().getVideoApi(),
        appointmentId: 'appointment-a',
        clinicId: 7,
      );
  final sent = <VideoSignalCreate>[];
  int polls = 0;
  bool deny = false, retry = false;
  @override
  Future<VideoSignalReceipt> send(
    String id,
    VideoSignalCreate input,
    CancelToken cancel,
  ) async {
    sent.add(input);
    if (retry && sent.length == 1) {
      throw DioException(
        requestOptions: RequestOptions(),
        type: DioExceptionType.connectionError,
      );
    }
    return VideoSignalReceipt(
      id: sent.length,
      clientId: input.clientId,
      epoch: input.epoch,
    );
  }

  @override
  Future<VideoSignalPage> signals(
    String id,
    String epoch,
    int after,
    CancelToken cancel,
  ) async {
    polls++;
    if (deny) {
      throw DioException(
        requestOptions: RequestOptions(),
        response: Response(requestOptions: RequestOptions(), statusCode: 403),
      );
    }
    return VideoSignalPage(
      signals: [],
      nextAfter: after,
      generatedAt: 1800000000000,
    );
  }
}

VideoSession admitted() =>
    VideoSession.fromJson(room(participant: 'clinician', state: 'admitted'));
void main() {
  test(
    'construction never acquires media; cancelled late media is released',
    () async {
      final gateway = TestGateway(),
          pending = Completer<MediaStream>(),
          stream = TestStream();
      var mediaReads = 0, peerCreates = 0;
      final call = NativePeerCall(
        gateway,
        onState: (_, _) {},
        onStreams: (_, _) {},
        media: (_) {
          mediaReads++;
          return pending.future;
        },
        peer: (_) async {
          peerCreates++;
          return TestPeer();
        },
      );
      expect(mediaReads, 0);
      final start = call.start(admitted(), audioOnly: true);
      expect(mediaReads, 1);
      await call.stop();
      pending.complete(stream);
      await start;
      expect(stream.track.stops, 1);
      expect(stream.disposals, 1);
      expect(peerCreates, 0);
    },
  );
  test(
    'offer precedes queued ICE and stop clears local track and peer once',
    () async {
      final gateway = TestGateway(), stream = TestStream(), peer = TestPeer();
      final phases = <NativeCallPhase>[];
      final call = NativePeerCall(
        gateway,
        onState: (phase, _) => phases.add(phase),
        onStreams: (_, _) {},
        media: (constraints) async {
          expect(constraints, {'audio': true, 'video': false});
          return stream;
        },
        peer: (_) async => peer,
      );
      await call.start(admitted(), audioOnly: true);
      await Future<void>.delayed(Duration.zero);
      expect(gateway.sent.map((s) => s.kind), [
        VideoSignalCreateKindEnum.offer,
        VideoSignalCreateKindEnum.ice,
      ]);
      call.mute(true);
      expect(stream.track.enabled, isFalse);
      peer.onConnectionState?.call(
        RTCPeerConnectionState.RTCPeerConnectionStateConnected,
      );
      expect(phases, contains(NativeCallPhase.connected));
      await call.stop();
      await call.stop();
      expect(stream.track.stops, 1);
      expect(peer.closed, 1);
      expect(peer.disposed, 1);
      expect(phases.last, NativeCallPhase.ended);
    },
  );
  test(
    'revoked signaling releases resources and reports fixed access failure',
    () async {
      final gateway = TestGateway()..deny = true,
          stream = TestStream(),
          peer = TestPeer();
      NativeCallFailure? failure;
      final call = NativePeerCall(
        gateway,
        onState: (_, reason) {
          failure = reason;
        },
        onStreams: (_, _) {},
        media: (_) async => stream,
        peer: (_) async => peer,
      );
      await call.start(admitted(), audioOnly: true);
      await Future<void>.delayed(Duration.zero);
      expect(failure, NativeCallFailure.access);
      expect(stream.track.stops, 1);
      expect(peer.closed, 1);
      final count = gateway.sent.length;
      peer.onIceCandidate?.call(RTCIceCandidate('late', '0', 0));
      expect(gateway.sent.length, count);
    },
  );
  test('transport retry preserves exact message identifier and body', () async {
    final gateway = TestGateway()..retry = true;
    final call = NativePeerCall(
      gateway,
      onState: (_, _) {},
      onStreams: (_, _) {},
      media: (_) async => TestStream(),
      peer: (_) async => TestPeer(),
    );
    await call.start(admitted(), audioOnly: true);
    expect(gateway.sent.length, greaterThanOrEqualTo(2));
    expect(gateway.sent[0].clientId, gateway.sent[1].clientId);
    expect(gateway.sent[0].payload, gateway.sent[1].payload);
    await call.stop();
  });
  test(
    'stop during peer creation closes the late peer and releases media',
    () async {
      final gateway = TestGateway(),
          stream = TestStream(),
          pending = Completer<RTCPeerConnection>(),
          peer = TestPeer();
      final call = NativePeerCall(
        gateway,
        onState: (_, _) {},
        onStreams: (_, _) {},
        media: (_) async => stream,
        peer: (_) => pending.future,
      );
      final start = call.start(admitted(), audioOnly: true);
      await Future<void>.delayed(Duration.zero);
      await call.stop();
      pending.complete(peer);
      await start;
      expect(stream.track.stops, 1);
      expect(peer.closed, 1);
      expect(peer.disposed, 1);
      expect(gateway.sent, isEmpty);
    },
  );
}
