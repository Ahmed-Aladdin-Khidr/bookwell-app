// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'publication_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(clinicPublication)
final clinicPublicationProvider = ClinicPublicationFamily._();

final class ClinicPublicationProvider
    extends
        $FunctionalProvider<
          AsyncValue<DirectorySettings>,
          DirectorySettings,
          FutureOr<DirectorySettings>
        >
    with
        $FutureModifier<DirectorySettings>,
        $FutureProvider<DirectorySettings> {
  ClinicPublicationProvider._({
    required ClinicPublicationFamily super.from,
    required (String, int) super.argument,
  }) : super(
         retry: directoryRetry,
         name: r'clinicPublicationProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$clinicPublicationHash();

  @override
  String toString() {
    return r'clinicPublicationProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  $FutureProviderElement<DirectorySettings> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<DirectorySettings> create(Ref ref) {
    final argument = this.argument as (String, int);
    return clinicPublication(ref, argument.$1, argument.$2);
  }

  @override
  bool operator ==(Object other) {
    return other is ClinicPublicationProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$clinicPublicationHash() => r'4e9713a244c602d16490ba66e0bbb64e3e71fcd0';

final class ClinicPublicationFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<DirectorySettings>, (String, int)> {
  ClinicPublicationFamily._()
    : super(
        retry: directoryRetry,
        name: r'clinicPublicationProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  ClinicPublicationProvider call(String uid, int clinicId) =>
      ClinicPublicationProvider._(argument: (uid, clinicId), from: this);

  @override
  String toString() => r'clinicPublicationProvider';
}
