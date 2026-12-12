// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'directory_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Public listings use the shared contract without creating a Firebase identity.

@ProviderFor(publicDirectoryApi)
final publicDirectoryApiProvider = PublicDirectoryApiProvider._();

/// Public listings use the shared contract without creating a Firebase identity.

final class PublicDirectoryApiProvider
    extends $FunctionalProvider<DirectoryApi, DirectoryApi, DirectoryApi>
    with $Provider<DirectoryApi> {
  /// Public listings use the shared contract without creating a Firebase identity.
  PublicDirectoryApiProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'publicDirectoryApiProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$publicDirectoryApiHash();

  @$internal
  @override
  $ProviderElement<DirectoryApi> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  DirectoryApi create(Ref ref) {
    return publicDirectoryApi(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(DirectoryApi value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<DirectoryApi>(value),
    );
  }
}

String _$publicDirectoryApiHash() =>
    r'0f5f1f69beea5421a4c7af51f74c50e0436af1ee';

@ProviderFor(publicClinics)
final publicClinicsProvider = PublicClinicsFamily._();

final class PublicClinicsProvider
    extends
        $FunctionalProvider<
          AsyncValue<DirectoryPage>,
          DirectoryPage,
          FutureOr<DirectoryPage>
        >
    with $FutureModifier<DirectoryPage>, $FutureProvider<DirectoryPage> {
  PublicClinicsProvider._({
    required PublicClinicsFamily super.from,
    required ({String specialty, String location, int after}) super.argument,
  }) : super(
         retry: directoryRetry,
         name: r'publicClinicsProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$publicClinicsHash();

  @override
  String toString() {
    return r'publicClinicsProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  $FutureProviderElement<DirectoryPage> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<DirectoryPage> create(Ref ref) {
    final argument =
        this.argument as ({String specialty, String location, int after});
    return publicClinics(
      ref,
      specialty: argument.specialty,
      location: argument.location,
      after: argument.after,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is PublicClinicsProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$publicClinicsHash() => r'1f977b9626f1bb34da6a4fca78f0417df1c6063e';

final class PublicClinicsFamily extends $Family
    with
        $FunctionalFamilyOverride<
          FutureOr<DirectoryPage>,
          ({String specialty, String location, int after})
        > {
  PublicClinicsFamily._()
    : super(
        retry: directoryRetry,
        name: r'publicClinicsProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  PublicClinicsProvider call({
    String specialty = '',
    String location = '',
    int after = 0,
  }) => PublicClinicsProvider._(
    argument: (specialty: specialty, location: location, after: after),
    from: this,
  );

  @override
  String toString() => r'publicClinicsProvider';
}

@ProviderFor(publicClinic)
final publicClinicProvider = PublicClinicFamily._();

final class PublicClinicProvider
    extends
        $FunctionalProvider<
          AsyncValue<PublicClinic>,
          PublicClinic,
          FutureOr<PublicClinic>
        >
    with $FutureModifier<PublicClinic>, $FutureProvider<PublicClinic> {
  PublicClinicProvider._({
    required PublicClinicFamily super.from,
    required String super.argument,
  }) : super(
         retry: directoryRetry,
         name: r'publicClinicProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$publicClinicHash();

  @override
  String toString() {
    return r'publicClinicProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<PublicClinic> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<PublicClinic> create(Ref ref) {
    final argument = this.argument as String;
    return publicClinic(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is PublicClinicProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$publicClinicHash() => r'b1b8e219ca6fdc6fece50d28aba728a4bccc9960';

final class PublicClinicFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<PublicClinic>, String> {
  PublicClinicFamily._()
    : super(
        retry: directoryRetry,
        name: r'publicClinicProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  PublicClinicProvider call(String slug) =>
      PublicClinicProvider._(argument: slug, from: this);

  @override
  String toString() => r'publicClinicProvider';
}
