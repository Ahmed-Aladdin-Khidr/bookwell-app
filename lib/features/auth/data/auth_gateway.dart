class AuthIdentity {
  const AuthIdentity({required this.uid, required this.verified});
  final String uid;
  final bool verified;
}

abstract interface class AuthGateway {
  Stream<AuthIdentity?> get identities;
  Future<void> google();
  Future<void> signIn(String email, String password);
  Future<void> signUp(String email, String password);
  Future<void> recover(String email);
  Future<void> verify();
  Future<AuthIdentity?> refresh();
  Future<void> signOut();
}
