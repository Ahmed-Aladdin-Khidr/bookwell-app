import '../../../core/analytics/native_usage_actions.dart';
import 'package:bookwell_sdk/bookwell_sdk.dart';
import 'package:dio/dio.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import '../../../core/network/api_providers.dart';
import 'directory_providers.dart';
part 'publication_provider.g.dart';

@Riverpod(retry: directoryRetry)
Future<DirectorySettings> clinicPublication(
  Ref ref,
  String uid,
  int clinicId,
) async {
  return loadNative(ref, UsageEventScreenEnum.clinicPublication, () async {
    final cancel = CancelToken();
    ref.onDispose(cancel.cancel);
    final result = await ref
        .watch(clinicApiProvider(uid))
        .getDirectoryApi()
        .getClinicDirectorySettings(clinicId: clinicId, cancelToken: cancel);
    if (result.data == null) throw const FormatException('missing_publication');
    return result.data!;
  });
}
