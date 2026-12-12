// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'invitation_flow.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Token is private memory, never a provider family key or serialized state field.

@ProviderFor(InvitationFlow)
final invitationFlowProvider = InvitationFlowFamily._();

/// Token is private memory, never a provider family key or serialized state field.
final class InvitationFlowProvider
    extends $NotifierProvider<InvitationFlow, InvitationFlowState> {
  /// Token is private memory, never a provider family key or serialized state field.
  InvitationFlowProvider._({
    required InvitationFlowFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'invitationFlowProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$invitationFlowHash();

  @override
  String toString() {
    return r'invitationFlowProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  InvitationFlow create() => InvitationFlow();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(InvitationFlowState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<InvitationFlowState>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is InvitationFlowProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$invitationFlowHash() => r'c9bb0d4ed561976f796c8b14685ca7502ea2d8ce';

/// Token is private memory, never a provider family key or serialized state field.

final class InvitationFlowFamily extends $Family
    with
        $ClassFamilyOverride<
          InvitationFlow,
          InvitationFlowState,
          InvitationFlowState,
          InvitationFlowState,
          String
        > {
  InvitationFlowFamily._()
    : super(
        retry: null,
        name: r'invitationFlowProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// Token is private memory, never a provider family key or serialized state field.

  InvitationFlowProvider call(String uid) =>
      InvitationFlowProvider._(argument: uid, from: this);

  @override
  String toString() => r'invitationFlowProvider';
}

/// Token is private memory, never a provider family key or serialized state field.

abstract class _$InvitationFlow extends $Notifier<InvitationFlowState> {
  late final _$args = ref.$arg as String;
  String get uid => _$args;

  InvitationFlowState build(String uid);
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<InvitationFlowState, InvitationFlowState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<InvitationFlowState, InvitationFlowState>,
              InvitationFlowState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, () => build(_$args));
  }
}
