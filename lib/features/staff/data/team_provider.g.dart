// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'team_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Generated loading/error/data state is scoped to the signed-in identity and clinic.

@ProviderFor(clinicTeam)
final clinicTeamProvider = ClinicTeamFamily._();

/// Generated loading/error/data state is scoped to the signed-in identity and clinic.

final class ClinicTeamProvider
    extends
        $FunctionalProvider<
          AsyncValue<ClinicTeam>,
          ClinicTeam,
          FutureOr<ClinicTeam>
        >
    with $FutureModifier<ClinicTeam>, $FutureProvider<ClinicTeam> {
  /// Generated loading/error/data state is scoped to the signed-in identity and clinic.
  ClinicTeamProvider._({
    required ClinicTeamFamily super.from,
    required (String, int) super.argument,
  }) : super(
         retry: null,
         name: r'clinicTeamProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$clinicTeamHash();

  @override
  String toString() {
    return r'clinicTeamProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  $FutureProviderElement<ClinicTeam> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<ClinicTeam> create(Ref ref) {
    final argument = this.argument as (String, int);
    return clinicTeam(ref, argument.$1, argument.$2);
  }

  @override
  bool operator ==(Object other) {
    return other is ClinicTeamProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$clinicTeamHash() => r'b4d1695e1955d29437b04ba68c301ee577ba45a9';

/// Generated loading/error/data state is scoped to the signed-in identity and clinic.

final class ClinicTeamFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<ClinicTeam>, (String, int)> {
  ClinicTeamFamily._()
    : super(
        retry: null,
        name: r'clinicTeamProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// Generated loading/error/data state is scoped to the signed-in identity and clinic.

  ClinicTeamProvider call(String uid, int clinicId) =>
      ClinicTeamProvider._(argument: (uid, clinicId), from: this);

  @override
  String toString() => r'clinicTeamProvider';
}
