import 'dart:convert';
import 'dart:typed_data';
import 'package:bookwell/core/network/clinic_client.dart';
import 'package:bookwell/features/video/data/video_gateway.dart';
import 'package:bookwell_sdk/bookwell_sdk.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

class VideoAdapter implements HttpClientAdapter {
  int status = 200;
  Object body = room();
  final requests = <RequestOptions>[];
  @override
  Future<ResponseBody> fetch(
    RequestOptions o,
    Stream<Uint8List>? stream,
    Future<void>? cancel,
  ) async {
    requests.add(o);
    expectSync(o.headers['Authorization'], 'Bearer synthetic-video-token');
    expectSync(o.headers['Cache-Control'], 'no-store');
    expectSync(o.followRedirects, isFalse);
    return ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Map<String, Object?> room({
  String participant = 'patient',
  String state = 'waiting',
  String epoch = 'epoch-a',
}) => {
  'sessionId': 'room-a',
  'epoch': epoch,
  'state': state,
  'participant': participant,
  'expiresAt': 1900000000000,
  'canAdmit': participant == 'clinician' && state == 'waiting',
  'canSignal': state == 'admitted',
  'connectivity': 'direct_only',
  'iceServers': state == 'admitted'
      ? [
          {
            'urls': ['stun:stun.cloudflare.com:3478'],
            'username': null,
            'credential': null,
          },
        ]
      : [],
  'generatedAt': 1800000000000,
  'refreshAfterSeconds': 3,
};
void main() {
  late VideoAdapter adapter;
  late NativeVideoGateway patient, clinician;
  setUp(() {
    adapter = VideoAdapter();
    final dio = Dio()..httpClientAdapter = adapter;
    final api = createClinicClient(
      () async => 'synthetic-video-token',
      transport: dio,
    ).getVideoApi();
    patient = NativeVideoGateway(api, appointmentId: 'appointment-a');
    clinician = NativeVideoGateway(
      api,
      appointmentId: 'appointment-a',
      clinicId: 7,
    );
  });
  test(
    'only authorized missing request becomes empty; denied lookup stays denied',
    () async {
      adapter.status = 404;
      adapter.body = {'code': 'video_not_requested'};
      expect(await patient.load(CancelToken()), isNull);
      adapter.body = {'code': 'video_not_found'};
      await expectLater(
        patient.load(CancelToken()),
        throwsA(isA<DioException>()),
      );
      adapter.status = 403;
      await expectLater(
        patient.load(CancelToken()),
        throwsA(isA<DioException>()),
      );
    },
  );
  test('role-bound private reads and explicit request payload', () async {
    expect(
      (await patient.load(CancelToken()))?.participant,
      VideoSessionParticipantEnum.patient,
    );
    await patient.request('retry-stable-id', CancelToken());
    expect(adapter.requests.last.method, 'POST');
    expect(
      jsonDecode(adapter.requests.last.data as String),
      containsPair('confirmRequest', true),
    );
    expect(
      jsonDecode(adapter.requests.last.data as String),
      containsPair('requestId', 'retry-stable-id'),
    );
    adapter.body = room(participant: 'clinician');
    await clinician.load(CancelToken());
    expect(adapter.requests.last.uri.path, contains('/clinics/7/'));
    await expectLater(clinician.request('id', CancelToken()), throwsStateError);
    await expectLater(
      patient.admit('epoch-a', 'id', CancelToken()),
      throwsStateError,
    );
  });
  test('reject wrong participant, room, epoch and unapproved relay', () async {
    adapter.body = room(participant: 'clinician');
    await expectLater(patient.load(CancelToken()), throwsFormatException);
    adapter.body = room(state: 'admitted');
    await expectLater(
      patient.session('other-room', CancelToken()),
      throwsFormatException,
    );
    await expectLater(
      patient.end('room-a', 'other-epoch', CancelToken()),
      throwsFormatException,
    );
    adapter.body = {...room(), 'connectivity': 'relay_available'};
    await expectLater(patient.load(CancelToken()), throwsFormatException);
    adapter.body = {...room(), 'canSignal': true};
    await expectLater(patient.load(CancelToken()), throwsFormatException);
  });
  test('admission rotates epoch and cannot remain waiting', () async {
    adapter.body = room(participant: 'clinician', state: 'admitted');
    await expectLater(
      clinician.admit('epoch-a', 'id', CancelToken()),
      throwsFormatException,
    );
    adapter.body = room(
      participant: 'clinician',
      state: 'admitted',
      epoch: 'epoch-b',
    );
    expect(
      (await clinician.admit('epoch-a', 'id', CancelToken())).epoch,
      'epoch-b',
    );
  });
  test(
    'signal page cannot rewind cursor or acknowledge another message',
    () async {
      adapter.body = {
        'signals': [],
        'nextAfter': 0,
        'generatedAt': 1800000000000,
      };
      await expectLater(
        patient.signals('room-a', 'epoch-a', 4, CancelToken()),
        throwsFormatException,
      );
      adapter.body = {'id': 1, 'clientId': 'other', 'epoch': 'epoch-a'};
      final input = VideoSignalCreate(
        clientId: 'message-a',
        epoch: 'epoch-a',
        kind: VideoSignalCreateKindEnum.offer,
        payload: '{}',
      );
      await expectLater(
        patient.send('room-a', input, CancelToken()),
        throwsFormatException,
      );
      adapter.body = {'id': 1, 'clientId': 'message-a', 'epoch': 'epoch-a'};
      expect((await patient.send('room-a', input, CancelToken())).id, 1);
    },
  );
}
