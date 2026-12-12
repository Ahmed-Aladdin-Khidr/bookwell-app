// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'account_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Riverpod generates loading/error/data state around the contract's Account.

@ProviderFor(account)
final accountProvider = AccountFamily._();

/// Riverpod generates loading/error/data state around the contract's Account.

final class AccountProvider
    extends $FunctionalProvider<AsyncValue<Account>, Account, FutureOr<Account>>
    with $FutureModifier<Account>, $FutureProvider<Account> {
  /// Riverpod generates loading/error/data state around the contract's Account.
  AccountProvider._({
    required AccountFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'accountProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$accountHash();

  @override
  String toString() {
    return r'accountProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<Account> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<Account> create(Ref ref) {
    final argument = this.argument as String;
    return account(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is AccountProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$accountHash() => r'fb210e7682f5a9b5d3d334c34d3eca52d89dff30';

/// Riverpod generates loading/error/data state around the contract's Account.

final class AccountFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<Account>, String> {
  AccountFamily._()
    : super(
        retry: null,
        name: r'accountProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// Riverpod generates loading/error/data state around the contract's Account.

  AccountProvider call(String uid) =>
      AccountProvider._(argument: uid, from: this);

  @override
  String toString() => r'accountProvider';
}
