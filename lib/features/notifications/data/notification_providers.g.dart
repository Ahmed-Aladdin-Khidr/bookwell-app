// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'notification_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(notificationSummary)
final notificationSummaryProvider = NotificationSummaryFamily._();

final class NotificationSummaryProvider
    extends
        $FunctionalProvider<
          NativeForegroundPoller<NativeNotificationSummary>,
          NativeForegroundPoller<NativeNotificationSummary>,
          NativeForegroundPoller<NativeNotificationSummary>
        >
    with $Provider<NativeForegroundPoller<NativeNotificationSummary>> {
  NotificationSummaryProvider._({
    required NotificationSummaryFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'notificationSummaryProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$notificationSummaryHash();

  @override
  String toString() {
    return r'notificationSummaryProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $ProviderElement<NativeForegroundPoller<NativeNotificationSummary>>
  $createElement($ProviderPointer pointer) => $ProviderElement(pointer);

  @override
  NativeForegroundPoller<NativeNotificationSummary> create(Ref ref) {
    final argument = this.argument as String;
    return notificationSummary(ref, argument);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(
    NativeForegroundPoller<NativeNotificationSummary> value,
  ) {
    return $ProviderOverride(
      origin: this,
      providerOverride:
          $SyncValueProvider<NativeForegroundPoller<NativeNotificationSummary>>(
            value,
          ),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is NotificationSummaryProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$notificationSummaryHash() =>
    r'9f7620dbb990c26cec173a9e72a91e0b3fbd98d2';

final class NotificationSummaryFamily extends $Family
    with
        $FunctionalFamilyOverride<
          NativeForegroundPoller<NativeNotificationSummary>,
          String
        > {
  NotificationSummaryFamily._()
    : super(
        retry: null,
        name: r'notificationSummaryProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  NotificationSummaryProvider call(String uid) =>
      NotificationSummaryProvider._(argument: uid, from: this);

  @override
  String toString() => r'notificationSummaryProvider';
}

@ProviderFor(notificationInbox)
final notificationInboxProvider = NotificationInboxFamily._();

final class NotificationInboxProvider
    extends
        $FunctionalProvider<
          NativeForegroundPoller<NativeInboxWindow>,
          NativeForegroundPoller<NativeInboxWindow>,
          NativeForegroundPoller<NativeInboxWindow>
        >
    with $Provider<NativeForegroundPoller<NativeInboxWindow>> {
  NotificationInboxProvider._({
    required NotificationInboxFamily super.from,
    required (String, int, bool) super.argument,
  }) : super(
         retry: null,
         name: r'notificationInboxProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$notificationInboxHash();

  @override
  String toString() {
    return r'notificationInboxProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  $ProviderElement<NativeForegroundPoller<NativeInboxWindow>> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  NativeForegroundPoller<NativeInboxWindow> create(Ref ref) {
    final argument = this.argument as (String, int, bool);
    return notificationInbox(ref, argument.$1, argument.$2, argument.$3);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(NativeForegroundPoller<NativeInboxWindow> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride:
          $SyncValueProvider<NativeForegroundPoller<NativeInboxWindow>>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is NotificationInboxProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$notificationInboxHash() => r'8b697d1cb937006c6b5000ad7db292e402d2dbf3';

final class NotificationInboxFamily extends $Family
    with
        $FunctionalFamilyOverride<
          NativeForegroundPoller<NativeInboxWindow>,
          (String, int, bool)
        > {
  NotificationInboxFamily._()
    : super(
        retry: null,
        name: r'notificationInboxProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  NotificationInboxProvider call(String uid, int pages, bool unreadOnly) =>
      NotificationInboxProvider._(
        argument: (uid, pages, unreadOnly),
        from: this,
      );

  @override
  String toString() => r'notificationInboxProvider';
}

@ProviderFor(notificationContext)
final notificationContextProvider = NotificationContextFamily._();

final class NotificationContextProvider
    extends
        $FunctionalProvider<
          NativeForegroundPoller<NativeNotificationContext>,
          NativeForegroundPoller<NativeNotificationContext>,
          NativeForegroundPoller<NativeNotificationContext>
        >
    with $Provider<NativeForegroundPoller<NativeNotificationContext>> {
  NotificationContextProvider._({
    required NotificationContextFamily super.from,
    required (String, int, String) super.argument,
  }) : super(
         retry: null,
         name: r'notificationContextProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$notificationContextHash();

  @override
  String toString() {
    return r'notificationContextProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  $ProviderElement<NativeForegroundPoller<NativeNotificationContext>>
  $createElement($ProviderPointer pointer) => $ProviderElement(pointer);

  @override
  NativeForegroundPoller<NativeNotificationContext> create(Ref ref) {
    final argument = this.argument as (String, int, String);
    return notificationContext(ref, argument.$1, argument.$2, argument.$3);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(
    NativeForegroundPoller<NativeNotificationContext> value,
  ) {
    return $ProviderOverride(
      origin: this,
      providerOverride:
          $SyncValueProvider<NativeForegroundPoller<NativeNotificationContext>>(
            value,
          ),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is NotificationContextProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$notificationContextHash() =>
    r'fd512404fb0b453003e2d9a1e06da62bac992915';

final class NotificationContextFamily extends $Family
    with
        $FunctionalFamilyOverride<
          NativeForegroundPoller<NativeNotificationContext>,
          (String, int, String)
        > {
  NotificationContextFamily._()
    : super(
        retry: null,
        name: r'notificationContextProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  NotificationContextProvider call(
    String uid,
    int clinicId,
    String appointmentId,
  ) => NotificationContextProvider._(
    argument: (uid, clinicId, appointmentId),
    from: this,
  );

  @override
  String toString() => r'notificationContextProvider';
}
