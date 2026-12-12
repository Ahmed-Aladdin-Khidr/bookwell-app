import 'package:bookwell_sdk/bookwell_sdk.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'clinic_client.dart';

part 'api_providers.g.dart';

/// Firebase initialization and auth UI are owned by the native auth feature.
@Riverpod(keepAlive: true)
IdTokenReader idTokenReader(Ref ref) =>
    () async => FirebaseAuth.instance.currentUser?.getIdToken();

@Riverpod(keepAlive: true)
BookwellSdk clinicApi(Ref ref) {
  final client = createClinicClient(ref.watch(idTokenReaderProvider));
  ref.onDispose(() => client.dio.close(force: true));
  return client;
}
