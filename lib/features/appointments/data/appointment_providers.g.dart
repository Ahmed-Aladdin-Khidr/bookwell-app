// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'appointment_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(bookingPreview)
final bookingPreviewProvider = BookingPreviewFamily._();

final class BookingPreviewProvider
    extends
        $FunctionalProvider<
          AsyncValue<BookingPreview>,
          BookingPreview,
          FutureOr<BookingPreview>
        >
    with $FutureModifier<BookingPreview>, $FutureProvider<BookingPreview> {
  BookingPreviewProvider._({
    required BookingPreviewFamily super.from,
    required (String, String) super.argument,
  }) : super(
         retry: directoryRetry,
         name: r'bookingPreviewProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$bookingPreviewHash();

  @override
  String toString() {
    return r'bookingPreviewProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  $FutureProviderElement<BookingPreview> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<BookingPreview> create(Ref ref) {
    final argument = this.argument as (String, String);
    return bookingPreview(ref, argument.$1, argument.$2);
  }

  @override
  bool operator ==(Object other) {
    return other is BookingPreviewProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$bookingPreviewHash() => r'60436440194f04402fade408060a43e8042c09ac';

final class BookingPreviewFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<BookingPreview>, (String, String)> {
  BookingPreviewFamily._()
    : super(
        retry: directoryRetry,
        name: r'bookingPreviewProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  BookingPreviewProvider call(String slug, String slotId) =>
      BookingPreviewProvider._(argument: (slug, slotId), from: this);

  @override
  String toString() => r'bookingPreviewProvider';
}

@ProviderFor(myAppointments)
final myAppointmentsProvider = MyAppointmentsFamily._();

final class MyAppointmentsProvider
    extends
        $FunctionalProvider<
          AsyncValue<PatientAppointmentPage>,
          PatientAppointmentPage,
          FutureOr<PatientAppointmentPage>
        >
    with
        $FutureModifier<PatientAppointmentPage>,
        $FutureProvider<PatientAppointmentPage> {
  MyAppointmentsProvider._({
    required MyAppointmentsFamily super.from,
    required String super.argument,
  }) : super(
         retry: directoryRetry,
         name: r'myAppointmentsProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$myAppointmentsHash();

  @override
  String toString() {
    return r'myAppointmentsProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<PatientAppointmentPage> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<PatientAppointmentPage> create(Ref ref) {
    final argument = this.argument as String;
    return myAppointments(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is MyAppointmentsProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$myAppointmentsHash() => r'c4dca61d274b34737f10765fe269b93e73bcb2e1';

final class MyAppointmentsFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<PatientAppointmentPage>, String> {
  MyAppointmentsFamily._()
    : super(
        retry: directoryRetry,
        name: r'myAppointmentsProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  MyAppointmentsProvider call(String uid) =>
      MyAppointmentsProvider._(argument: uid, from: this);

  @override
  String toString() => r'myAppointmentsProvider';
}
