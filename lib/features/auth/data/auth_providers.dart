import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'auth_gateway.dart';
import 'firebase_auth_gateway.dart';
part 'auth_providers.g.dart';

@riverpod
Future<AuthGateway> authGateway(Ref ref) => FirebaseAuthGateway.create();
@riverpod
Stream<AuthIdentity?> authIdentity(Ref ref) async* {
  final gateway = await ref.watch(authGatewayProvider.future);
  yield* gateway.identities;
}
