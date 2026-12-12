import 'dart:ui';
import 'package:riverpod_annotation/riverpod_annotation.dart';
part 'app_language.g.dart';

@riverpod
class AppLanguage extends _$AppLanguage {
  @override
  String build() =>
      PlatformDispatcher.instance.locale.languageCode == 'ar' ? 'ar' : 'en';
  void toggle() => state = state == 'ar' ? 'en' : 'ar';
}
