import 'package:bookwell_sdk/bookwell_sdk.dart';
import 'package:dio/dio.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import '../../../core/network/api_providers.dart';
import '../../../core/analytics/native_usage_actions.dart';
part 'calendly_provider.g.dart';

/// Contract-driven state scoped to verified Firebase identity and clinic.
/// Provider consent stays in the ordinary external browser, never a WebView.
@riverpod
Future<CalendlyConnection> clinicianCalendly(
  Ref ref,
  String uid,
  int clinicId,
) {
  final cancel = CancelToken();
  ref.onDispose(cancel.cancel);
  return measureNative(
    ref,
    UsageEventScreenEnum.clinicianIntegrations,
    UsageEventActionEnum.viewCalendly,
    () async {
      final value =
          (await ref
                  .watch(clinicApiProvider(uid))
                  .getCalendlyApi()
                  .getCalendlyConnection(
                    clinicId: clinicId,
                    cancelToken: cancel,
                  ))
              .data;
      if (value == null) {
        throw const FormatException('missing_calendly_connection');
      }
      return value;
    },
  );
}
