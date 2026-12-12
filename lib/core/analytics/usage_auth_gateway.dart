import 'package:bookwell_sdk/bookwell_sdk.dart';
import '../../features/auth/data/auth_gateway.dart';
import 'native_usage.dart';
import 'native_usage_actions.dart';

class UsageAuthGateway implements AuthGateway {
  UsageAuthGateway(this.inner, this.readUsage);
  final AuthGateway inner;
  final NativeUsage? Function() readUsage;
  @override
  Stream<AuthIdentity?> get identities => inner.identities;
  Future<T> _run<T>(
    UsageEventScreenEnum screen,
    UsageEventActionEnum action,
    Future<T> Function() operation,
  ) async {
    final finish = readUsage()?.start(screen, action);
    try {
      final result = await operation();
      finish?.call(UsageEventOutcomeEnum.success);
      return result;
    } catch (error) {
      finish?.call(nativeOutcome(error));
      rethrow;
    }
  }

  @override
  Future<void> google() => _run(
    UsageEventScreenEnum.signin,
    UsageEventActionEnum.signInGoogle,
    inner.google,
  );
  @override
  Future<void> signIn(String email, String password) => _run(
    UsageEventScreenEnum.signin,
    UsageEventActionEnum.signInEmail,
    () => inner.signIn(email, password),
  );
  @override
  Future<void> signUp(String email, String password) => _run(
    UsageEventScreenEnum.signup,
    UsageEventActionEnum.signup,
    () => inner.signUp(email, password),
  );
  @override
  Future<void> recover(String email) => _run(
    UsageEventScreenEnum.recovery,
    UsageEventActionEnum.resetPassword,
    () => inner.recover(email),
  );
  @override
  Future<void> verify() => _run(
    UsageEventScreenEnum.verification,
    UsageEventActionEnum.verifyEmail,
    inner.verify,
  );
  @override
  Future<AuthIdentity?> refresh() async {
    final finish = readUsage()?.start(
      UsageEventScreenEnum.verification,
      UsageEventActionEnum.checkVerification,
    );
    try {
      final result = await inner.refresh();
      finish?.call(
        result?.verified == true
            ? UsageEventOutcomeEnum.success
            : result == null
            ? UsageEventOutcomeEnum.permission
            : UsageEventOutcomeEnum.verificationRequired,
      );
      return result;
    } catch (error) {
      finish?.call(nativeOutcome(error));
      rethrow;
    }
  }

  @override
  Future<void> signOut() => _run(
    UsageEventScreenEnum.profile,
    UsageEventActionEnum.signOut,
    inner.signOut,
  );
}
