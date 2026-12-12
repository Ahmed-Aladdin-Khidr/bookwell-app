// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'reception_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(clinicAppointments)
final clinicAppointmentsProvider = ClinicAppointmentsFamily._();

final class ClinicAppointmentsProvider
    extends
        $FunctionalProvider<
          AsyncValue<StaffAppointmentPage>,
          StaffAppointmentPage,
          FutureOr<StaffAppointmentPage>
        >
    with
        $FutureModifier<StaffAppointmentPage>,
        $FutureProvider<StaffAppointmentPage> {
  ClinicAppointmentsProvider._({
    required ClinicAppointmentsFamily super.from,
    required (String, int, String, String, String) super.argument,
  }) : super(
         retry: directoryRetry,
         name: r'clinicAppointmentsProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$clinicAppointmentsHash();

  @override
  String toString() {
    return r'clinicAppointmentsProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  $FutureProviderElement<StaffAppointmentPage> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<StaffAppointmentPage> create(Ref ref) {
    final argument = this.argument as (String, int, String, String, String);
    return clinicAppointments(
      ref,
      argument.$1,
      argument.$2,
      argument.$3,
      argument.$4,
      argument.$5,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is ClinicAppointmentsProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$clinicAppointmentsHash() =>
    r'eb89f82ad34f08dc69d87e8beaaa4d33ef43a8c4';

final class ClinicAppointmentsFamily extends $Family
    with
        $FunctionalFamilyOverride<
          FutureOr<StaffAppointmentPage>,
          (String, int, String, String, String)
        > {
  ClinicAppointmentsFamily._()
    : super(
        retry: directoryRetry,
        name: r'clinicAppointmentsProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  ClinicAppointmentsProvider call(
    String uid,
    int clinicId,
    String day,
    String zone,
    String permissionScope,
  ) => ClinicAppointmentsProvider._(
    argument: (uid, clinicId, day, zone, permissionScope),
    from: this,
  );

  @override
  String toString() => r'clinicAppointmentsProvider';
}
