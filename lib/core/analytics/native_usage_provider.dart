import 'package:bookwell_sdk/bookwell_sdk.dart';
import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../i18n/app_language.dart';
import '../network/clinic_client.dart';
import 'native_usage.dart';
part 'native_usage_provider.g.dart';

const usageOptOutKey = 'bookwell.analytics.optOut';

class SharedUsagePreferences implements UsagePreferences {
  @override
  Future<bool> readEnabled() async =>
      (await SharedPreferences.getInstance()).getBool(usageOptOutKey) != true;
  @override
  Future<bool> writeEnabled(bool enabled) async =>
      (await SharedPreferences.getInstance()).setBool(usageOptOutKey, !enabled);
}

@Riverpod(keepAlive: true)
Future<NativeUsage> nativeUsage(Ref ref) async {
  final platform = switch (defaultTargetPlatform) {
    TargetPlatform.android => UsageEventPlatformEnum.android,
    TargetPlatform.iOS => UsageEventPlatformEnum.ios,
    _ => throw UnsupportedError('native_platform_required'),
  };
  // This generated public operation never asks Firebase for a guest or bearer identity.
  final client = createClinicClient(() async => null);
  final service = NativeUsage(
    preferences: SharedUsagePreferences(),
    platform: platform,
    language: () => ref.read(appLanguageProvider) == 'ar'
        ? UsageEventLanguageEnum.ar
        : UsageEventLanguageEnum.en,
    device: () {
      final views = PlatformDispatcher.instance.views;
      if (views.isEmpty) return UsageEventDeviceEnum.mobile;
      final view = views.first;
      return view.physicalSize.shortestSide / view.devicePixelRatio >= 600
          ? UsageEventDeviceEnum.tablet
          : UsageEventDeviceEnum.mobile;
    },
    send: (batch) async {
      await client.getAnalyticsApi().submitEvents(usageBatch: batch);
    },
  );
  ref.onDispose(() {
    service.dispose();
    client.dio.close(force: true);
  });
  await service.initialize();
  return service;
}

@Riverpod(keepAlive: true)
class NativeAuthUsageScreen extends _$NativeAuthUsageScreen {
  @override
  UsageEventScreenEnum build() => UsageEventScreenEnum.signin;
  void show(UsageEventScreenEnum screen) => state = screen;
}
