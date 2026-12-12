// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'api_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Firebase initialization and auth UI are owned by the native auth feature.

@ProviderFor(idTokenReader)
final idTokenReaderProvider = IdTokenReaderProvider._();

/// Firebase initialization and auth UI are owned by the native auth feature.

final class IdTokenReaderProvider
    extends $FunctionalProvider<IdTokenReader, IdTokenReader, IdTokenReader>
    with $Provider<IdTokenReader> {
  /// Firebase initialization and auth UI are owned by the native auth feature.
  IdTokenReaderProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'idTokenReaderProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$idTokenReaderHash();

  @$internal
  @override
  $ProviderElement<IdTokenReader> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  IdTokenReader create(Ref ref) {
    return idTokenReader(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(IdTokenReader value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<IdTokenReader>(value),
    );
  }
}

String _$idTokenReaderHash() => r'a9b9c3183a9dae6e73bd4989aef22ee8b4ea9114';

@ProviderFor(clinicApi)
final clinicApiProvider = ClinicApiProvider._();

final class ClinicApiProvider
    extends $FunctionalProvider<BookwellSdk, BookwellSdk, BookwellSdk>
    with $Provider<BookwellSdk> {
  ClinicApiProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'clinicApiProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$clinicApiHash();

  @$internal
  @override
  $ProviderElement<BookwellSdk> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  BookwellSdk create(Ref ref) {
    return clinicApi(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(BookwellSdk value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<BookwellSdk>(value),
    );
  }
}

String _$clinicApiHash() => r'bc93b321c78314149dc7fe29284f4a190755eb7e';
