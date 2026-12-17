import 'dart:ui';
import 'package:bookwell/core/i18n/app_language.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'device locale preference selects Arabic and supported fallback order',
    () {
      expect(
        preferredAppLanguage(const [Locale('ar', 'EG'), Locale('en', 'US')]),
        'ar',
      );
      expect(
        preferredAppLanguage(const [Locale('en', 'GB'), Locale('ar')]),
        'en',
      );
      expect(
        preferredAppLanguage(const [Locale('fr', 'FR'), Locale('ar', 'SA')]),
        'ar',
      );
      expect(preferredAppLanguage(const [Locale('fr')]), 'en');
      expect(preferredAppLanguage(const []), 'en');
    },
  );
}
