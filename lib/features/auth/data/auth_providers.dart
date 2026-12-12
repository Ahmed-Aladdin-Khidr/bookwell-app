import '../../../core/analytics/usage_auth_gateway.dart';
import '../../../core/analytics/native_usage_provider.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'auth_gateway.dart';
import 'firebase_auth_gateway.dart';
part 'auth_providers.g.dart';

@riverpod
Future<AuthGateway> authGateway(Ref ref) async => UsageAuthGateway(
  await FirebaseAuthGateway.create(),
  () => ref.read(nativeUsageProvider).asData?.value,
);
@riverpod
Stream<AuthIdentity?> authIdentity(Ref ref) async* {
  final gateway = await ref.watch(authGatewayProvider.future);
  yield* gateway.identities;
}
