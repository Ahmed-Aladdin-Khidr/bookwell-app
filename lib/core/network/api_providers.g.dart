// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'api_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Firebase initialization and auth UI are owned by the native auth feature.

@ProviderFor(idTokenReader)
final idTokenReaderProvider = IdTokenReaderFamily._();

/// Firebase initialization and auth UI are owned by the native auth feature.

final class IdTokenReaderProvider
    extends $FunctionalProvider<IdTokenReader, IdTokenReader, IdTokenReader>
    with $Provider<IdTokenReader> {
  /// Firebase initialization and auth UI are owned by the native auth feature.
  IdTokenReaderProvider._({
    required IdTokenReaderFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'idTokenReaderProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$idTokenReaderHash();

  @override
  String toString() {
    return r'idTokenReaderProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $ProviderElement<IdTokenReader> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  IdTokenReader create(Ref ref) {
    final argument = this.argument as String;
    return idTokenReader(ref, argument);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(IdTokenReader value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<IdTokenReader>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is IdTokenReaderProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$idTokenReaderHash() => r'0349e75422844569cadb62785aead0ac2abb5021';

/// Firebase initialization and auth UI are owned by the native auth feature.

final class IdTokenReaderFamily extends $Family
    with $FunctionalFamilyOverride<IdTokenReader, String> {
  IdTokenReaderFamily._()
    : super(
        retry: null,
        name: r'idTokenReaderProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// Firebase initialization and auth UI are owned by the native auth feature.

  IdTokenReaderProvider call(String uid) =>
      IdTokenReaderProvider._(argument: uid, from: this);

  @override
  String toString() => r'idTokenReaderProvider';
}

@ProviderFor(clinicApi)
final clinicApiProvider = ClinicApiFamily._();

final class ClinicApiProvider
    extends $FunctionalProvider<BookwellSdk, BookwellSdk, BookwellSdk>
    with $Provider<BookwellSdk> {
  ClinicApiProvider._({
    required ClinicApiFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'clinicApiProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$clinicApiHash();

  @override
  String toString() {
    return r'clinicApiProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $ProviderElement<BookwellSdk> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  BookwellSdk create(Ref ref) {
    final argument = this.argument as String;
    return clinicApi(ref, argument);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(BookwellSdk value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<BookwellSdk>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is ClinicApiProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$clinicApiHash() => r'd663ad1dee8562dadc6979621835949166632952';

final class ClinicApiFamily extends $Family
    with $FunctionalFamilyOverride<BookwellSdk, String> {
  ClinicApiFamily._()
    : super(
        retry: null,
        name: r'clinicApiProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  ClinicApiProvider call(String uid) =>
      ClinicApiProvider._(argument: uid, from: this);

  @override
  String toString() => r'clinicApiProvider';
}
