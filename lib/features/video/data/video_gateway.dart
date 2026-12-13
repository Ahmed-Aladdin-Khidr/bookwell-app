import 'package:bookwell_sdk/bookwell_sdk.dart';
import 'package:dio/dio.dart';

/// Private, identity-bound transport supplied by clinicApiProvider(uid).
/// Opening a consultation never acquires media or admits a participant.
class NativeVideoGateway {
  NativeVideoGateway(this.api, {required this.appointmentId, this.clinicId});
  final VideoApi api;
  final String appointmentId;
  final int? clinicId;
  bool get clinician => clinicId != null;

  VideoSession checked(VideoSession? room, {String? id, String? epoch}) {
    if (room == null ||
        room.sessionId.isEmpty ||
        room.epoch.isEmpty ||
        room.expiresAt <= 0 ||
        room.generatedAt <= 0 ||
        room.participant !=
            (clinician
                ? VideoSessionParticipantEnum.clinician
                : VideoSessionParticipantEnum.patient) ||
        (id != null && room.sessionId != id) ||
        (epoch != null && room.epoch != epoch) ||
        room.connectivity != VideoSessionConnectivityEnum.directOnly ||
        room.iceServers.any(
          (s) =>
              s.username != null ||
              s.credential != null ||
              s.urls.any((u) => u != 'stun:stun.cloudflare.com:3478'),
        ) ||
        (room.state != VideoSessionStateEnum.admitted &&
            (room.canSignal || room.iceServers.isNotEmpty)) ||
        (room.canAdmit &&
            (!clinician || room.state != VideoSessionStateEnum.waiting))) {
      throw const FormatException('invalid_video_session');
    }
    return room;
  }

  Future<VideoSession?> load(CancelToken cancel) async {
    try {
      return checked(
        (clinician
                ? await api.getClinicVideoConsultation(
                    clinicId: clinicId!,
                    appointmentId: appointmentId,
                    cancelToken: cancel,
                  )
                : await api.getMyVideoConsultation(
                    appointmentId: appointmentId,
                    cancelToken: cancel,
                  ))
            .data,
      );
    } on DioException catch (error) {
      final body = error.response?.data;
      if (error.response?.statusCode == 404 &&
          body is Map &&
          body['code'] == 'video_not_requested') {
        return null;
      }
      rethrow;
    }
  }

  Future<VideoSession> request(String requestId, CancelToken cancel) async {
    if (clinician) throw StateError('invalid_video_action');
    return checked(
      (await api.requestVideoConsultation(
        appointmentId: appointmentId,
        videoRequest: VideoRequest(confirmRequest: true, requestId: requestId),
        cancelToken: cancel,
      )).data,
    );
  }

  Future<VideoSession> admit(
    String epoch,
    String requestId,
    CancelToken cancel,
  ) async {
    if (!clinician) throw StateError('invalid_video_action');
    final room = checked(
      (await api.admitVideoConsultation(
        clinicId: clinicId!,
        appointmentId: appointmentId,
        videoAdmission: VideoAdmission(
          confirmAdmission: true,
          epoch: epoch,
          requestId: requestId,
        ),
        cancelToken: cancel,
      )).data,
    );
    if (room.state == VideoSessionStateEnum.waiting || room.epoch == epoch) {
      throw const FormatException('invalid_video_admission');
    }
    return room;
  }

  Future<VideoSession> session(String id, CancelToken cancel) async => checked(
    (await api.getVideoSession(sessionId: id, cancelToken: cancel)).data,
    id: id,
  );

  Future<VideoSession> end(String id, String epoch, CancelToken cancel) async =>
      checked(
        (await api.endVideoConsultation(
          sessionId: id,
          videoEnd: VideoEnd(confirmEnd: true, epoch: epoch),
          cancelToken: cancel,
        )).data,
        id: id,
        epoch: epoch,
      );

  Future<VideoSignalPage> signals(
    String id,
    String epoch,
    int after,
    CancelToken cancel,
  ) async {
    if (after < 0) throw const FormatException('invalid_video_cursor');
    final page = (await api.getVideoSignals(
      sessionId: id,
      epoch: epoch,
      after: after,
      cancelToken: cancel,
    )).data;
    if (page == null) throw const FormatException('missing_video_signals');
    var previous = after;
    for (final item in page.signals) {
      if (item.epoch != epoch || item.id <= previous) {
        throw const FormatException('invalid_video_signals');
      }
      previous = item.id;
    }
    if (page.nextAfter != previous) {
      throw const FormatException('invalid_video_cursor');
    }
    return page;
  }

  Future<VideoSignalReceipt> send(
    String id,
    VideoSignalCreate input,
    CancelToken cancel,
  ) async {
    final receipt = (await api.sendVideoSignal(
      sessionId: id,
      videoSignalCreate: input,
      cancelToken: cancel,
    )).data;
    if (receipt == null ||
        receipt.id <= 0 ||
        receipt.clientId != input.clientId ||
        receipt.epoch != input.epoch) {
      throw const FormatException('invalid_video_receipt');
    }
    return receipt;
  }
}
