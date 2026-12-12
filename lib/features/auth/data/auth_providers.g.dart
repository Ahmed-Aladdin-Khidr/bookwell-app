// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'auth_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(authGateway)
final authGatewayProvider = AuthGatewayProvider._();

final class AuthGatewayProvider
    extends
        $FunctionalProvider<
          AsyncValue<AuthGateway>,
          AuthGateway,
          FutureOr<AuthGateway>
        >
    with $FutureModifier<AuthGateway>, $FutureProvider<AuthGateway> {
  AuthGatewayProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'authGatewayProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$authGatewayHash();

  @$internal
  @override
  $FutureProviderElement<AuthGateway> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<AuthGateway> create(Ref ref) {
    return authGateway(ref);
  }
}

String _$authGatewayHash() => r'b47921ba84d0a4d7db21f3d975ca0b2ac1454018';

@ProviderFor(authIdentity)
final authIdentityProvider = AuthIdentityProvider._();

final class AuthIdentityProvider
    extends
        $FunctionalProvider<
          AsyncValue<AuthIdentity?>,
          AuthIdentity?,
          Stream<AuthIdentity?>
        >
    with $FutureModifier<AuthIdentity?>, $StreamProvider<AuthIdentity?> {
  AuthIdentityProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'authIdentityProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$authIdentityHash();

  @$internal
  @override
  $StreamProviderElement<AuthIdentity?> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<AuthIdentity?> create(Ref ref) {
    return authIdentity(ref);
  }
}

String _$authIdentityHash() => r'48c4472de22237537c4da1efc0c6e6e05bac0276';
