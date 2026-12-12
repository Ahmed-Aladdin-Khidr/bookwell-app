import 'package:bookwell_sdk/bookwell_sdk.dart';
import 'package:dio/dio.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import '../../../core/network/api_providers.dart';

part 'account_provider.g.dart';

/// Riverpod generates loading/error/data state around the contract's Account.
@riverpod
Future<Account> account(Ref ref, String uid) async {
  final cancel = CancelToken();
  ref.onDispose(cancel.cancel);
  final response = await ref
      .watch(clinicApiProvider(uid))
      .getAccountApi()
      .createSession(cancelToken: cancel);
  final data = response.data;
  if (data == null) throw const FormatException('missing_account');
  return data;
}
