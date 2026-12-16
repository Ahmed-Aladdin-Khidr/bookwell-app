import 'dart:ui';
import 'package:riverpod_annotation/riverpod_annotation.dart';
part 'app_language.g.dart';

@riverpod
class AppLanguage extends _$AppLanguage {
  @override
  String build() =>
      PlatformDispatcher.instance.locale.languageCode == 'ar' ? 'ar' : 'en';
  void select(String value) {
    if (value != 'en' && value != 'ar') throw ArgumentError('invalid_language');
    state = value;
  }

  void toggle() => state = state == 'ar' ? 'en' : 'ar';
}
