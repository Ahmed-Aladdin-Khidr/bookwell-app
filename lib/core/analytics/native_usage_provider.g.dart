// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'native_usage_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(nativeUsage)
final nativeUsageProvider = NativeUsageProvider._();

final class NativeUsageProvider
    extends
        $FunctionalProvider<
          AsyncValue<NativeUsage>,
          NativeUsage,
          FutureOr<NativeUsage>
        >
    with $FutureModifier<NativeUsage>, $FutureProvider<NativeUsage> {
  NativeUsageProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'nativeUsageProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$nativeUsageHash();

  @$internal
  @override
  $FutureProviderElement<NativeUsage> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<NativeUsage> create(Ref ref) {
    return nativeUsage(ref);
  }
}

String _$nativeUsageHash() => r'517cf4d25d4f761d75c914b10439376b9f3988d0';

@ProviderFor(NativeAuthUsageScreen)
final nativeAuthUsageScreenProvider = NativeAuthUsageScreenProvider._();

final class NativeAuthUsageScreenProvider
    extends $NotifierProvider<NativeAuthUsageScreen, UsageEventScreenEnum> {
  NativeAuthUsageScreenProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'nativeAuthUsageScreenProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$nativeAuthUsageScreenHash();

  @$internal
  @override
  NativeAuthUsageScreen create() => NativeAuthUsageScreen();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(UsageEventScreenEnum value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<UsageEventScreenEnum>(value),
    );
  }
}

String _$nativeAuthUsageScreenHash() =>
    r'a538f1275754e2f72f8cdffdf32f7211939dad3a';

abstract class _$NativeAuthUsageScreen extends $Notifier<UsageEventScreenEnum> {
  UsageEventScreenEnum build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<UsageEventScreenEnum, UsageEventScreenEnum>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<UsageEventScreenEnum, UsageEventScreenEnum>,
              UsageEventScreenEnum,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
