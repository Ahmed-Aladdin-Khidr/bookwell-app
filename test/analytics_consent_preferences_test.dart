import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:bookwell/core/analytics/native_usage_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));
  test('fresh and legacy installations have no analytics consent', () async {
    final preferences = SharedUsagePreferences();
    expect(await preferences.readEnabled(), false);
    SharedPreferences.setMockInitialValues({usageOptOutKey: false});
    expect(await preferences.readEnabled(), false);
  });
  test(
    'only explicit current consent enables analytics and withdrawal persists',
    () async {
      final preferences = SharedUsagePreferences();
      expect(await preferences.writeEnabled(true), true);
      expect(await preferences.readEnabled(), true);
      expect(await preferences.writeEnabled(false), true);
      expect(await SharedUsagePreferences().readEnabled(), false);
    },
  );
  test(
    'expired, future, malformed and obsolete records remain disabled',
    () async {
      final now = DateTime.now().millisecondsSinceEpoch;
      for (final value in [
        jsonEncode({
          'version': 1,
          'accepted': true,
          'at': now - 181 * 86400000,
        }),
        jsonEncode({'version': 1, 'accepted': true, 'at': now + 86400000}),
        jsonEncode({'version': 0, 'accepted': true, 'at': now}),
        jsonEncode({
          'version': 1,
          'accepted': true,
          'at': now,
          'extra': 'unknown',
        }),
        'invalid',
      ]) {
        SharedPreferences.setMockInitialValues({usageConsentKey: value});
        expect(await SharedUsagePreferences().readEnabled(), false);
      }
    },
  );
}
