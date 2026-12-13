// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'calendly_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Contract-driven state scoped to verified Firebase identity and clinic.
/// Provider consent stays in the ordinary external browser, never a WebView.

@ProviderFor(clinicianCalendly)
final clinicianCalendlyProvider = ClinicianCalendlyFamily._();

/// Contract-driven state scoped to verified Firebase identity and clinic.
/// Provider consent stays in the ordinary external browser, never a WebView.

final class ClinicianCalendlyProvider
    extends
        $FunctionalProvider<
          AsyncValue<CalendlyConnection>,
          CalendlyConnection,
          FutureOr<CalendlyConnection>
        >
    with
        $FutureModifier<CalendlyConnection>,
        $FutureProvider<CalendlyConnection> {
  /// Contract-driven state scoped to verified Firebase identity and clinic.
  /// Provider consent stays in the ordinary external browser, never a WebView.
  ClinicianCalendlyProvider._({
    required ClinicianCalendlyFamily super.from,
    required (String, int) super.argument,
  }) : super(
         retry: null,
         name: r'clinicianCalendlyProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$clinicianCalendlyHash();

  @override
  String toString() {
    return r'clinicianCalendlyProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  $FutureProviderElement<CalendlyConnection> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<CalendlyConnection> create(Ref ref) {
    final argument = this.argument as (String, int);
    return clinicianCalendly(ref, argument.$1, argument.$2);
  }

  @override
  bool operator ==(Object other) {
    return other is ClinicianCalendlyProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$clinicianCalendlyHash() => r'4d5cd0fcc5c795b202fd4e0501e0b72f0250038a';

/// Contract-driven state scoped to verified Firebase identity and clinic.
/// Provider consent stays in the ordinary external browser, never a WebView.

final class ClinicianCalendlyFamily extends $Family
    with
        $FunctionalFamilyOverride<FutureOr<CalendlyConnection>, (String, int)> {
  ClinicianCalendlyFamily._()
    : super(
        retry: null,
        name: r'clinicianCalendlyProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// Contract-driven state scoped to verified Firebase identity and clinic.
  /// Provider consent stays in the ordinary external browser, never a WebView.

  ClinicianCalendlyProvider call(String uid, int clinicId) =>
      ClinicianCalendlyProvider._(argument: (uid, clinicId), from: this);

  @override
  String toString() => r'clinicianCalendlyProvider';
}
