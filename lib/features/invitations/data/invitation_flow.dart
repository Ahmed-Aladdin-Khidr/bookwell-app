import '../../../core/analytics/native_usage_provider.dart';
import '../../../core/analytics/native_usage_actions.dart';
import 'package:bookwell_sdk/bookwell_sdk.dart';
import 'package:dio/dio.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import '../../../core/network/api_providers.dart';
import '../../profile/data/account_provider.dart';
part 'invitation_flow.g.dart';

class InvitationFlowState {
  const InvitationFlowState({
    this.preview,
    this.busy = false,
    this.joining = false,
    this.failed = false,
    this.canRetry = false,
    this.invalid = false,
  });
  final InvitationPreview? preview;
  final bool busy, joining, failed, canRetry, invalid;
}

String? invitationToken(String link) {
  final uri = Uri.tryParse(link.trim());
  if (uri == null ||
      uri.scheme != 'https' ||
      uri.host != 'app.bookwell.aladdinpop.com' ||
      uri.port != 443 ||
      uri.userInfo.isNotEmpty ||
      uri.query.isNotEmpty ||
      !const ['/app', '/app/', '/ar/app', '/ar/app/'].contains(uri.path)) {
    return null;
  }
  return RegExp(
    r'^invite=([A-Za-z0-9_-]{43})$',
  ).firstMatch(uri.fragment)?.group(1);
}

/// Token is private memory, never a provider family key or serialized state field.
@riverpod
class InvitationFlow extends _$InvitationFlow {
  String? _token;
  CancelToken? _request;
  @override
  InvitationFlowState build(String uid) {
    ref.watch(clinicApiProvider(uid));
    _request?.cancel();
    _token = null;
    ref.onDispose(() {
      _request?.cancel();
      _token = null;
    });
    return const InvitationFlowState();
  }

  void dismiss() {
    _request?.cancel();
    _token = null;
    state = const InvitationFlowState();
  }

  Future<void> review(String link) async {
    if (state.busy) return;
    _token = invitationToken(link);
    if (_token == null) {
      state = const InvitationFlowState(invalid: true);
      return;
    }
    await retry();
  }

  Future<void> retry() async {
    if (state.busy || _token == null) return;
    final finish = ref
        .read(nativeUsageProvider)
        .asData
        ?.value
        .start(
          UsageEventScreenEnum.staffJoin,
          UsageEventActionEnum.reviewInvite,
        );
    final token = _token!;
    final cancel = CancelToken();
    _request = cancel;
    state = const InvitationFlowState(busy: true);
    try {
      final preview =
          (await ref
                  .read(clinicApiProvider(uid))
                  .getStaffApi()
                  .previewInvitation(
                    invitationAccept: InvitationAccept(token: token),
                    cancelToken: cancel,
                  ))
              .data;
      if (preview == null) throw const FormatException('missing_preview');
      finish?.call(UsageEventOutcomeEnum.success);
      if (ref.mounted && !cancel.isCancelled) {
        state = InvitationFlowState(preview: preview);
      }
    } catch (error) {
      finish?.call(nativeOutcome(error));
      if (ref.mounted && !cancel.isCancelled) {
        state = const InvitationFlowState(failed: true, canRetry: true);
      }
    }
  }

  Future<void> join() async {
    if (state.busy || state.preview == null || _token == null) return;
    final preview = state.preview!;
    if (preview.status == InvitationPreviewStatusEnum.accepted) {
      dismiss();
      ref.invalidate(accountProvider(uid));
      return;
    }
    final finish = ref
        .read(nativeUsageProvider)
        .asData
        ?.value
        .start(
          UsageEventScreenEnum.staffJoin,
          UsageEventActionEnum.acceptInvite,
        );
    final cancel = CancelToken();
    _request = cancel;
    state = InvitationFlowState(preview: preview, busy: true, joining: true);
    try {
      final result =
          (await ref
                  .read(clinicApiProvider(uid))
                  .getStaffApi()
                  .acceptInvitation(
                    invitationAccept: InvitationAccept(token: _token!),
                    cancelToken: cancel,
                  ))
              .data;
      if (result == null) throw const FormatException('missing_membership');
      finish?.call(UsageEventOutcomeEnum.success);
      if (ref.mounted && !cancel.isCancelled) {
        _token = null;
        state = const InvitationFlowState();
        ref.invalidate(accountProvider(uid));
      }
    } catch (error) {
      finish?.call(nativeOutcome(error));
      if (ref.mounted && !cancel.isCancelled) {
        state = InvitationFlowState(
          preview: preview,
          failed: true,
          joining: true,
        );
      }
    }
  }
}
