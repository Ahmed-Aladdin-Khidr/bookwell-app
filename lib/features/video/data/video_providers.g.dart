// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'video_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(nativeVideoGateway)
final nativeVideoGatewayProvider = NativeVideoGatewayFamily._();

final class NativeVideoGatewayProvider
    extends
        $FunctionalProvider<
          NativeVideoGateway,
          NativeVideoGateway,
          NativeVideoGateway
        >
    with $Provider<NativeVideoGateway> {
  NativeVideoGatewayProvider._({
    required NativeVideoGatewayFamily super.from,
    required (String, String, int?) super.argument,
  }) : super(
         retry: null,
         name: r'nativeVideoGatewayProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$nativeVideoGatewayHash();

  @override
  String toString() {
    return r'nativeVideoGatewayProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  $ProviderElement<NativeVideoGateway> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  NativeVideoGateway create(Ref ref) {
    final argument = this.argument as (String, String, int?);
    return nativeVideoGateway(ref, argument.$1, argument.$2, argument.$3);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(NativeVideoGateway value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<NativeVideoGateway>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is NativeVideoGatewayProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$nativeVideoGatewayHash() =>
    r'57dcb9163ae312acbbe290bd19332aa5eb490112';

final class NativeVideoGatewayFamily extends $Family
    with $FunctionalFamilyOverride<NativeVideoGateway, (String, String, int?)> {
  NativeVideoGatewayFamily._()
    : super(
        retry: null,
        name: r'nativeVideoGatewayProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  NativeVideoGatewayProvider call(
    String uid,
    String appointmentId,
    int? clinicId,
  ) => NativeVideoGatewayProvider._(
    argument: (uid, appointmentId, clinicId),
    from: this,
  );

  @override
  String toString() => r'nativeVideoGatewayProvider';
}

/// UID-scoped, foreground-only status reads; no microphone or camera side effects.

@ProviderFor(nativeVideoRoom)
final nativeVideoRoomProvider = NativeVideoRoomFamily._();

/// UID-scoped, foreground-only status reads; no microphone or camera side effects.

final class NativeVideoRoomProvider
    extends
        $FunctionalProvider<
          NativeForegroundPoller<VideoSession?>,
          NativeForegroundPoller<VideoSession?>,
          NativeForegroundPoller<VideoSession?>
        >
    with $Provider<NativeForegroundPoller<VideoSession?>> {
  /// UID-scoped, foreground-only status reads; no microphone or camera side effects.
  NativeVideoRoomProvider._({
    required NativeVideoRoomFamily super.from,
    required (String, String, int?) super.argument,
  }) : super(
         retry: null,
         name: r'nativeVideoRoomProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$nativeVideoRoomHash();

  @override
  String toString() {
    return r'nativeVideoRoomProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  $ProviderElement<NativeForegroundPoller<VideoSession?>> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  NativeForegroundPoller<VideoSession?> create(Ref ref) {
    final argument = this.argument as (String, String, int?);
    return nativeVideoRoom(ref, argument.$1, argument.$2, argument.$3);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(NativeForegroundPoller<VideoSession?> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride:
          $SyncValueProvider<NativeForegroundPoller<VideoSession?>>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is NativeVideoRoomProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$nativeVideoRoomHash() => r'713da550e86a8873709e40e04fed622ef82df55d';

/// UID-scoped, foreground-only status reads; no microphone or camera side effects.

final class NativeVideoRoomFamily extends $Family
    with
        $FunctionalFamilyOverride<
          NativeForegroundPoller<VideoSession?>,
          (String, String, int?)
        > {
  NativeVideoRoomFamily._()
    : super(
        retry: null,
        name: r'nativeVideoRoomProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// UID-scoped, foreground-only status reads; no microphone or camera side effects.

  NativeVideoRoomProvider call(
    String uid,
    String appointmentId,
    int? clinicId,
  ) => NativeVideoRoomProvider._(
    argument: (uid, appointmentId, clinicId),
    from: this,
  );

  @override
  String toString() => r'nativeVideoRoomProvider';
}
