import 'package:bookwell_sdk/bookwell_sdk.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'clinic_client.dart';

part 'api_providers.g.dart';

/// Firebase initialization and auth UI are owned by the native auth feature.
@riverpod
IdTokenReader idTokenReader(Ref ref, String uid) => () async {
  final user = FirebaseAuth.instance.currentUser;
  if (user == null || user.uid != uid || !user.emailVerified) {
    throw StateError('sign_in_required');
  }
  final token = await user.getIdToken();
  if (FirebaseAuth.instance.currentUser?.uid != uid) {
    throw StateError('identity_changed');
  }
  return token;
};

@riverpod
BookwellSdk clinicApi(Ref ref, String uid) {
  final client = createClinicClient(ref.watch(idTokenReaderProvider(uid)));
  ref.onDispose(() => client.dio.close(force: true));
  return client;
}
