import '../../../core/analytics/native_usage_actions.dart';
import 'package:bookwell_sdk/bookwell_sdk.dart';
import 'package:dio/dio.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import '../../../core/network/api_providers.dart';
part 'team_provider.g.dart';

class ClinicTeam {
  ClinicTeam(this.staff, this.invitations);
  final StaffPage staff;
  final InvitationsPage invitations;
}

/// Generated loading/error/data state is scoped to the signed-in identity and clinic.
@riverpod
Future<ClinicTeam> clinicTeam(Ref ref, String uid, int clinicId) async {
  return loadNative(ref, UsageEventScreenEnum.staffTeam, () async {
    final cancel = CancelToken();
    ref.onDispose(cancel.cancel);
    final api = ref.watch(clinicApiProvider(uid)).getStaffApi();
    final results = await Future.wait([
      api.getStaff(clinicId: clinicId, limit: 25, cancelToken: cancel),
      api.getInvitations(clinicId: clinicId, limit: 25, cancelToken: cancel),
    ]);
    final staff = results[0].data as StaffPage?,
        invitations = results[1].data as InvitationsPage?;
    if (staff == null || invitations == null) {
      throw const FormatException('missing_team');
    }
    return ClinicTeam(staff, invitations);
  });
}
