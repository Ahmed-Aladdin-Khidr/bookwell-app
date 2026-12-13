// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'queue_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(publicQueueApi)
final publicQueueApiProvider = PublicQueueApiProvider._();

final class PublicQueueApiProvider
    extends $FunctionalProvider<QueueApi, QueueApi, QueueApi>
    with $Provider<QueueApi> {
  PublicQueueApiProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'publicQueueApiProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$publicQueueApiHash();

  @$internal
  @override
  $ProviderElement<QueueApi> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  QueueApi create(Ref ref) {
    return publicQueueApi(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(QueueApi value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<QueueApi>(value),
    );
  }
}

String _$publicQueueApiHash() => r'721cfb299eb8c1b078043c20eecec9a7c46a4cd8';

@ProviderFor(publicLiveQueue)
final publicLiveQueueProvider = PublicLiveQueueFamily._();

final class PublicLiveQueueProvider
    extends
        $FunctionalProvider<
          NativeForegroundPoller<ClinicQueue>,
          NativeForegroundPoller<ClinicQueue>,
          NativeForegroundPoller<ClinicQueue>
        >
    with $Provider<NativeForegroundPoller<ClinicQueue>> {
  PublicLiveQueueProvider._({
    required PublicLiveQueueFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'publicLiveQueueProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$publicLiveQueueHash();

  @override
  String toString() {
    return r'publicLiveQueueProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $ProviderElement<NativeForegroundPoller<ClinicQueue>> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  NativeForegroundPoller<ClinicQueue> create(Ref ref) {
    final argument = this.argument as String;
    return publicLiveQueue(ref, argument);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(NativeForegroundPoller<ClinicQueue> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<NativeForegroundPoller<ClinicQueue>>(
        value,
      ),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is PublicLiveQueueProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$publicLiveQueueHash() => r'c42bd63af693a199961122d150f1aa29a7712a85';

final class PublicLiveQueueFamily extends $Family
    with
        $FunctionalFamilyOverride<NativeForegroundPoller<ClinicQueue>, String> {
  PublicLiveQueueFamily._()
    : super(
        retry: null,
        name: r'publicLiveQueueProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  PublicLiveQueueProvider call(String slug) =>
      PublicLiveQueueProvider._(argument: slug, from: this);

  @override
  String toString() => r'publicLiveQueueProvider';
}

@ProviderFor(patientLiveQueue)
final patientLiveQueueProvider = PatientLiveQueueFamily._();

final class PatientLiveQueueProvider
    extends
        $FunctionalProvider<
          NativeForegroundPoller<MyAppointmentQueue>,
          NativeForegroundPoller<MyAppointmentQueue>,
          NativeForegroundPoller<MyAppointmentQueue>
        >
    with $Provider<NativeForegroundPoller<MyAppointmentQueue>> {
  PatientLiveQueueProvider._({
    required PatientLiveQueueFamily super.from,
    required (String, String) super.argument,
  }) : super(
         retry: null,
         name: r'patientLiveQueueProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$patientLiveQueueHash();

  @override
  String toString() {
    return r'patientLiveQueueProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  $ProviderElement<NativeForegroundPoller<MyAppointmentQueue>> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  NativeForegroundPoller<MyAppointmentQueue> create(Ref ref) {
    final argument = this.argument as (String, String);
    return patientLiveQueue(ref, argument.$1, argument.$2);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(NativeForegroundPoller<MyAppointmentQueue> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride:
          $SyncValueProvider<NativeForegroundPoller<MyAppointmentQueue>>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is PatientLiveQueueProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$patientLiveQueueHash() => r'1dc185d76154afa3819e7c9f8df3f37a56191fcf';

final class PatientLiveQueueFamily extends $Family
    with
        $FunctionalFamilyOverride<
          NativeForegroundPoller<MyAppointmentQueue>,
          (String, String)
        > {
  PatientLiveQueueFamily._()
    : super(
        retry: null,
        name: r'patientLiveQueueProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  PatientLiveQueueProvider call(String uid, String appointmentId) =>
      PatientLiveQueueProvider._(argument: (uid, appointmentId), from: this);

  @override
  String toString() => r'patientLiveQueueProvider';
}

@ProviderFor(staffLiveQueue)
final staffLiveQueueProvider = StaffLiveQueueFamily._();

final class StaffLiveQueueProvider
    extends
        $FunctionalProvider<
          NativeForegroundPoller<StaffQueueWindow>,
          NativeForegroundPoller<StaffQueueWindow>,
          NativeForegroundPoller<StaffQueueWindow>
        >
    with $Provider<NativeForegroundPoller<StaffQueueWindow>> {
  StaffLiveQueueProvider._({
    required StaffLiveQueueFamily super.from,
    required (String, int, String, int) super.argument,
  }) : super(
         retry: null,
         name: r'staffLiveQueueProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$staffLiveQueueHash();

  @override
  String toString() {
    return r'staffLiveQueueProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  $ProviderElement<NativeForegroundPoller<StaffQueueWindow>> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  NativeForegroundPoller<StaffQueueWindow> create(Ref ref) {
    final argument = this.argument as (String, int, String, int);
    return staffLiveQueue(
      ref,
      argument.$1,
      argument.$2,
      argument.$3,
      argument.$4,
    );
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(NativeForegroundPoller<StaffQueueWindow> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride:
          $SyncValueProvider<NativeForegroundPoller<StaffQueueWindow>>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is StaffLiveQueueProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$staffLiveQueueHash() => r'a9a5924862ba473d4f1f217e43d43eb5d3413cbc';

final class StaffLiveQueueFamily extends $Family
    with
        $FunctionalFamilyOverride<
          NativeForegroundPoller<StaffQueueWindow>,
          (String, int, String, int)
        > {
  StaffLiveQueueFamily._()
    : super(
        retry: null,
        name: r'staffLiveQueueProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  StaffLiveQueueProvider call(
    String uid,
    int clinicId,
    String permissionScope,
    int pages,
  ) => StaffLiveQueueProvider._(
    argument: (uid, clinicId, permissionScope, pages),
    from: this,
  );

  @override
  String toString() => r'staffLiveQueueProvider';
}
