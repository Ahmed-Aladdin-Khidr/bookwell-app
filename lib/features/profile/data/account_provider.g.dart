// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'account_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Riverpod generates loading/error/data state around the contract's Account.

@ProviderFor(account)
final accountProvider = AccountProvider._();

/// Riverpod generates loading/error/data state around the contract's Account.

final class AccountProvider
    extends $FunctionalProvider<AsyncValue<Account>, Account, FutureOr<Account>>
    with $FutureModifier<Account>, $FutureProvider<Account> {
  /// Riverpod generates loading/error/data state around the contract's Account.
  AccountProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'accountProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$accountHash();

  @$internal
  @override
  $FutureProviderElement<Account> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<Account> create(Ref ref) {
    return account(ref);
  }
}

String _$accountHash() => r'977ae25030df8c4f5c2429d1baa2c3d6a75501c5';
