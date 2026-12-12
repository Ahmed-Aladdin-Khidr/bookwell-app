import '../../../core/analytics/native_usage_actions.dart';
import 'package:bookwell_sdk/bookwell_sdk.dart';
import 'package:dio/dio.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import '../../../core/network/clinic_client.dart';
part 'directory_providers.g.dart';

// Show a clear retry action instead of silently repeating failed public requests.
Duration? directoryRetry(int retryCount, Object error) => null;

/// Public listings use the shared contract without creating a Firebase identity.
@riverpod
DirectoryApi publicDirectoryApi(Ref ref) {
  final client = createClinicClient(() async => null);
  ref.onDispose(() => client.dio.close(force: true));
  return client.getDirectoryApi();
}

@Riverpod(retry: directoryRetry)
Future<DirectoryPage> publicClinics(
  Ref ref, {
  String specialty = '',
  String location = '',
  int after = 0,
}) async {
  return loadNative(ref, UsageEventScreenEnum.clinicDirectory, () async {
    final cancel = CancelToken();
    ref.onDispose(cancel.cancel);
    final result = await ref
        .watch(publicDirectoryApiProvider)
        .listPublicClinics(
          specialty: specialty.isEmpty ? null : specialty,
          location: location.isEmpty ? null : location,
          after: after,
          limit: 12,
          cancelToken: cancel,
        );
    if (result.data == null) throw const FormatException('missing_directory');
    return result.data!;
  });
}

@Riverpod(retry: directoryRetry)
Future<PublicClinic> publicClinic(Ref ref, String slug) async {
  if (!RegExp(
    r'^clinic-[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
  ).hasMatch(slug)) {
    throw const FormatException('invalid_clinic');
  }
  return loadNative(ref, UsageEventScreenEnum.clinicDirectory, () async {
    final cancel = CancelToken();
    ref.onDispose(cancel.cancel);
    final result = await ref
        .watch(publicDirectoryApiProvider)
        .getPublicClinic(slug: slug, cancelToken: cancel);
    if (result.data == null) throw const FormatException('missing_clinic');
    return result.data!;
  });
}
