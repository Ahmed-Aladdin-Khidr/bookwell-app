import 'dart:ui';
import 'package:riverpod_annotation/riverpod_annotation.dart';
part 'app_language.g.dart';

String preferredAppLanguage(List<Locale> locales) {
  for (final locale in locales) {
    final language = locale.languageCode.toLowerCase();
    if (language == 'ar' || language == 'en') return language;
  }
  return 'en';
}

@riverpod
class AppLanguage extends _$AppLanguage {
  @override
  String build() => preferredAppLanguage(PlatformDispatcher.instance.locales);

  void select(String value) {
    if (value != 'en' && value != 'ar') throw ArgumentError('invalid_language');
    state = value;
  }

  void toggle() => state = state == 'ar' ? 'en' : 'ar';
}
