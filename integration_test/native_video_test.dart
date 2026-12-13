import 'dart:io' show Platform;
import 'package:bookwell/features/video/data/video_gateway.dart';
import 'package:bookwell/features/video/domain/native_peer_call.dart';
import 'package:bookwell_sdk/bookwell_sdk.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:integration_test/integration_test.dart';
import '../test/native_video_screen_test.dart' as screen;
import '../test/native_video_gateway_test.dart' show room;

/// Synthetic, memory-only signaling; real native WebRTC peers/media/renderers.
/// No Firebase identity, network API, external STUN or patient records.
class NativeLoopbackGateway extends NativeVideoGateway {
  NativeLoopbackGateway(this.wire, this.role)
    : super(
        BookwellSdk().getVideoApi(),
        appointmentId: 'synthetic-appointment',
        clinicId: role == 'clinician' ? 7 : null,
      );
  final List<({String sender, VideoSignal message})> wire;
  final String role;
  @override
  Future<VideoSignalReceipt> send(
    String id,
    VideoSignalCreate input,
    CancelToken cancel,
  ) async {
    if (cancel.isCancelled) throw cancel.cancelError!;
    final previous = wire.where(
      (item) => item.sender == role && item.message.clientId == input.clientId,
    );
    final message = previous.isNotEmpty
        ? previous.first.message
        : VideoSignal(
            id: wire.length + 1,
            clientId: input.clientId,
            epoch: input.epoch,
            kind: VideoSignalKindEnum.values.byName(input.kind.name),
            payload: input.payload,
          );
    if (previous.isEmpty) wire.add((sender: role, message: message));
    return VideoSignalReceipt(
      id: message.id,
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
    if (cancel.isCancelled) throw cancel.cancelError!;
    final messages = wire
        .where((item) => item.sender != role && item.message.id > after)
        .map((item) => item.message)
        .toList();
    return VideoSignalPage(
      signals: messages,
      nextAfter: messages.isEmpty ? after : messages.last.id,
      generatedAt: DateTime.now().millisecondsSinceEpoch,
    );
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  screen.main();
  testWidgets('native peers exchange media and clean up after ending', (
    tester,
  ) async {
    final wire = <({String sender, VideoSignal message})>[];
    // Simulator-only diagnostic: bypass its failing VoiceProcessing audio unit.
    // Physical-device audio processing and production defaults remain unproven.
    if (Platform.isIOS) {
      await WebRTC.initialize(options: {'bypassVoiceProcessing': true});
    }
    debugPrint('native-video-stage: initialize-renderer');
    final renderer = RTCVideoRenderer();
    await renderer.initialize();
    final phases = <String, NativeCallPhase>{};
    final streams = <MediaStream>[];
    var rendered = false;
    final hasCamera = Platform.isAndroid;
    var remoteAudio = false;
    renderer.onFirstFrameRendered = () {
      rendered = true;
    };
    final clinician = NativePeerCall(
      NativeLoopbackGateway(wire, 'clinician'),
      onState: (phase, _) {
        phases['clinician'] = phase;
      },
      onStreams: (local, remote) {
        if (local != null) streams.add(local);
      },
    );
    final patient = NativePeerCall(
      NativeLoopbackGateway(wire, 'patient'),
      onState: (phase, _) {
        phases['patient'] = phase;
      },
      onStreams: (local, remote) {
        if (local != null) streams.add(local);
        remoteAudio =
            remoteAudio || (remote?.getAudioTracks().isNotEmpty == true);
        renderer.srcObject = remote;
      },
    );
    try {
      await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: RTCVideoView(renderer))),
      );
      final clinicianRoom = VideoSession.fromJson({
        ...room(participant: 'clinician', state: 'admitted'),
        'iceServers': [],
      });
      final patientRoom = VideoSession.fromJson({
        ...room(state: 'admitted'),
        'iceServers': [],
      });
      debugPrint('native-video-stage: start-clinician');
      await clinician.start(clinicianRoom, audioOnly: !hasCamera);
      debugPrint('native-video-stage: clinician-started');
      await patient.start(patientRoom, audioOnly: true);
      debugPrint('native-video-stage: patient-started');
      final deadline = DateTime.now().add(const Duration(seconds: 40));
      while (DateTime.now().isBefore(deadline) &&
          ((hasCamera ? !rendered : !remoteAudio) ||
              phases.values
                      .where((p) => p == NativeCallPhase.connected)
                      .length !=
                  2)) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(phases['clinician'], NativeCallPhase.connected);
      expect(phases['patient'], NativeCallPhase.connected);
      expect(remoteAudio, isTrue);
      if (hasCamera) {
        expect(rendered, isTrue);
        expect(renderer.videoWidth, greaterThan(0));
        expect(renderer.videoHeight, greaterThan(0));
      }
      // flutter_webrtc deliberately omits camera capture on iOS Simulator.
      // The iOS simulator proves native audio peers and renderer initialization only.
      expect(
        wire.any((item) => item.message.kind == VideoSignalKindEnum.offer),
        isTrue,
      );
      expect(
        wire.any((item) => item.message.kind == VideoSignalKindEnum.answer),
        isTrue,
      );
      expect(
        wire.any((item) => item.message.kind == VideoSignalKindEnum.ice),
        isTrue,
      );
      clinician.mute(true);
      clinician.pauseCamera(true);
      final tracks = streams.expand((s) => s.getTracks()).toSet();
      await clinician.stop();
      await patient.stop();
      expect(phases.values.every((p) => p == NativeCallPhase.ended), isTrue);
      // Native stop completion is awaited; resource state is platform checked by the calls above.
      expect(tracks, isNotEmpty);
      final count = wire.length;
      await tester.pump(const Duration(seconds: 4));
      expect(wire.length, count);
    } finally {
      await clinician.stop();
      await patient.stop();
      renderer.srcObject = null;
      await tester.pumpWidget(const SizedBox.shrink());
      await renderer.dispose();
    }
  });
}
