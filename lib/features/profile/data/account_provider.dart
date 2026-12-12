import 'package:bookwell_sdk/bookwell_sdk.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import '../../../core/network/api_providers.dart';

part 'account_provider.g.dart';

/// Riverpod generates loading/error/data state around the contract's Account.
@riverpod
Future<Account> account(Ref ref) async {
  final response = await ref
      .watch(clinicApiProvider)
      .getAccountApi()
      .getAccount();
  final data = response.data;
  if (data == null) throw const FormatException('missing_account');
  return data;
}
