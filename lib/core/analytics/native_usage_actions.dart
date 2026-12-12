import 'package:flutter_riverpod/flutter_riverpod.dart' show WidgetRef;
import 'package:bookwell_sdk/bookwell_sdk.dart';
import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'native_usage_provider.dart';

UsageEventOutcomeEnum nativeOutcome(Object error) {
  if (error is GoogleSignInException &&
      error.code == GoogleSignInExceptionCode.canceled) {
    return UsageEventOutcomeEnum.cancelled;
  }
  if (error is FirebaseAuthException) {
    if (error.code == 'network-request-failed') {
      return UsageEventOutcomeEnum.network;
    }
    if (error.code == 'too-many-requests') {
      return UsageEventOutcomeEnum.unavailable;
    }
  }
  if (error is DioException) {
    if (error.type == DioExceptionType.cancel) {
      return UsageEventOutcomeEnum.cancelled;
    }
    if ([
      DioExceptionType.connectionTimeout,
      DioExceptionType.sendTimeout,
      DioExceptionType.receiveTimeout,
    ].contains(error.type)) {
      return UsageEventOutcomeEnum.timeout;
    }
    if (error.type == DioExceptionType.connectionError) {
      return UsageEventOutcomeEnum.network;
    }
    return switch (error.response?.statusCode) {
      401 || 403 => UsageEventOutcomeEnum.permission,
      400 => UsageEventOutcomeEnum.validation,
      409 => UsageEventOutcomeEnum.conflict,
      429 || 503 => UsageEventOutcomeEnum.unavailable,
      _ => UsageEventOutcomeEnum.unknown,
    };
  }
  return UsageEventOutcomeEnum.unknown;
}

Future<T> measureNative<T>(
  Ref ref,
  UsageEventScreenEnum screen,
  UsageEventActionEnum action,
  Future<T> Function() operation,
) async {
  final finish = ref
      .read(nativeUsageProvider)
      .asData
      ?.value
      .start(screen, action);
  try {
    final result = await operation();
    finish?.call(UsageEventOutcomeEnum.success);
    return result;
  } catch (error) {
    finish?.call(nativeOutcome(error));
    rethrow;
  }
}

Future<T> loadNative<T>(
  Ref ref,
  UsageEventScreenEnum screen,
  Future<T> Function() operation,
) async {
  final service = ref.read(nativeUsageProvider).asData?.value,
      watch = Stopwatch()..start();
  final epoch = service?.epoch, allowed = service?.enabled == true;
  bool current() => allowed && service?.epoch == epoch;
  try {
    final result = await operation();
    if (current()) {
      service?.track(
        UsageEventEventEnum.loadComplete,
        screen,
        outcome: UsageEventOutcomeEnum.success,
        duration: watch.elapsedMilliseconds,
      );
    }
    return result;
  } catch (error) {
    final outcome = nativeOutcome(error);
    if (current() && outcome != UsageEventOutcomeEnum.cancelled) {
      service?.track(
        UsageEventEventEnum.appError,
        screen,
        outcome: outcome,
        duration: watch.elapsedMilliseconds,
      );
    }
    rethrow;
  }
}

void Function(UsageEventOutcomeEnum) startNativeAction(
  WidgetRef ref,
  UsageEventScreenEnum screen,
  UsageEventActionEnum action,
) =>
    ref.read(nativeUsageProvider).asData?.value.start(screen, action) ?? (_) {};

void Function(UsageEventOutcomeEnum) startNativeLoad(
  WidgetRef ref,
  UsageEventScreenEnum screen,
) {
  final usage = ref.read(nativeUsageProvider).asData?.value;
  final allowed = usage?.enabled == true, epoch = usage?.epoch;
  final watch = Stopwatch()..start();
  var finished = false;
  return (outcome) {
    if (finished) return;
    finished = true;
    if (!allowed ||
        usage?.epoch != epoch ||
        outcome == UsageEventOutcomeEnum.cancelled) {
      return;
    }
    usage?.track(
      outcome == UsageEventOutcomeEnum.success
          ? UsageEventEventEnum.loadComplete
          : UsageEventEventEnum.appError,
      screen,
      outcome: outcome,
      duration: watch.elapsedMilliseconds,
    );
  };
}
