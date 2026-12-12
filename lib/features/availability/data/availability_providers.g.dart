// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'availability_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(publicAvailabilityApi)
final publicAvailabilityApiProvider = PublicAvailabilityApiProvider._();

final class PublicAvailabilityApiProvider
    extends
        $FunctionalProvider<AvailabilityApi, AvailabilityApi, AvailabilityApi>
    with $Provider<AvailabilityApi> {
  PublicAvailabilityApiProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'publicAvailabilityApiProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$publicAvailabilityApiHash();

  @$internal
  @override
  $ProviderElement<AvailabilityApi> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  AvailabilityApi create(Ref ref) {
    return publicAvailabilityApi(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AvailabilityApi value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AvailabilityApi>(value),
    );
  }
}

String _$publicAvailabilityApiHash() =>
    r'56cd8907b77408b692c64816a38b653a92edbf28';

@ProviderFor(publicSlots)
final publicSlotsProvider = PublicSlotsFamily._();

final class PublicSlotsProvider
    extends
        $FunctionalProvider<
          AsyncValue<PublicSlotPage>,
          PublicSlotPage,
          FutureOr<PublicSlotPage>
        >
    with $FutureModifier<PublicSlotPage>, $FutureProvider<PublicSlotPage> {
  PublicSlotsProvider._({
    required PublicSlotsFamily super.from,
    required String super.argument,
  }) : super(
         retry: directoryRetry,
         name: r'publicSlotsProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$publicSlotsHash();

  @override
  String toString() {
    return r'publicSlotsProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<PublicSlotPage> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<PublicSlotPage> create(Ref ref) {
    final argument = this.argument as String;
    return publicSlots(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is PublicSlotsProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$publicSlotsHash() => r'56c1643f9fb46532d28b119179f96ce9771af6ec';

final class PublicSlotsFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<PublicSlotPage>, String> {
  PublicSlotsFamily._()
    : super(
        retry: directoryRetry,
        name: r'publicSlotsProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  PublicSlotsProvider call(String slug) =>
      PublicSlotsProvider._(argument: slug, from: this);

  @override
  String toString() => r'publicSlotsProvider';
}

@ProviderFor(managedSlots)
final managedSlotsProvider = ManagedSlotsFamily._();

final class ManagedSlotsProvider
    extends
        $FunctionalProvider<
          AsyncValue<ManagedSlotPage>,
          ManagedSlotPage,
          FutureOr<ManagedSlotPage>
        >
    with $FutureModifier<ManagedSlotPage>, $FutureProvider<ManagedSlotPage> {
  ManagedSlotsProvider._({
    required ManagedSlotsFamily super.from,
    required (String, int) super.argument,
  }) : super(
         retry: directoryRetry,
         name: r'managedSlotsProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$managedSlotsHash();

  @override
  String toString() {
    return r'managedSlotsProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  $FutureProviderElement<ManagedSlotPage> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<ManagedSlotPage> create(Ref ref) {
    final argument = this.argument as (String, int);
    return managedSlots(ref, argument.$1, argument.$2);
  }

  @override
  bool operator ==(Object other) {
    return other is ManagedSlotsProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$managedSlotsHash() => r'b37dabd2745634075bba148b55ad83c43d26e44b';

final class ManagedSlotsFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<ManagedSlotPage>, (String, int)> {
  ManagedSlotsFamily._()
    : super(
        retry: directoryRetry,
        name: r'managedSlotsProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  ManagedSlotsProvider call(String uid, int clinicId) =>
      ManagedSlotsProvider._(argument: (uid, clinicId), from: this);

  @override
  String toString() => r'managedSlotsProvider';
}

@ProviderFor(availabilityPractitioners)
final availabilityPractitionersProvider = AvailabilityPractitionersFamily._();

final class AvailabilityPractitionersProvider
    extends
        $FunctionalProvider<
          AsyncValue<StaffPage>,
          StaffPage,
          FutureOr<StaffPage>
        >
    with $FutureModifier<StaffPage>, $FutureProvider<StaffPage> {
  AvailabilityPractitionersProvider._({
    required AvailabilityPractitionersFamily super.from,
    required (String, int) super.argument,
  }) : super(
         retry: directoryRetry,
         name: r'availabilityPractitionersProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$availabilityPractitionersHash();

  @override
  String toString() {
    return r'availabilityPractitionersProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  $FutureProviderElement<StaffPage> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<StaffPage> create(Ref ref) {
    final argument = this.argument as (String, int);
    return availabilityPractitioners(ref, argument.$1, argument.$2);
  }

  @override
  bool operator ==(Object other) {
    return other is AvailabilityPractitionersProvider &&
        other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$availabilityPractitionersHash() =>
    r'9169af30fd010583c408b3a4badde09175d790c8';

final class AvailabilityPractitionersFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<StaffPage>, (String, int)> {
  AvailabilityPractitionersFamily._()
    : super(
        retry: directoryRetry,
        name: r'availabilityPractitionersProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  AvailabilityPractitionersProvider call(String uid, int clinicId) =>
      AvailabilityPractitionersProvider._(
        argument: (uid, clinicId),
        from: this,
      );

  @override
  String toString() => r'availabilityPractitionersProvider';
}
