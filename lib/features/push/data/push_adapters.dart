import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:bookwell_sdk/bookwell_sdk.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../domain/push_controller.dart';

String pushUuid() {
  final random = Random.secure();
  final bytes = List.generate(16, (_) => random.nextInt(256));
  bytes[6] = (bytes[6] & 15) | 64;
  bytes[8] = (bytes[8] & 63) | 128;
  final hex = bytes.map((n) => n.toRadixString(16).padLeft(2, '0')).join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}

class SharedPushStore implements PushStore {
  static const key = 'bookwell.push.installation.v1';
  @override
  Future<PushRecord?> read() async {
    final raw = (await SharedPreferences.getInstance()).getString(key);
    if (raw == null) return null;
    try {
      final value = jsonDecode(raw) as Map<String, dynamic>;
      if (value['actor'] is! String ||
          value['id'] is! String ||
          value['version'] is! int ||
          value['optedIn'] is! bool) {
        return null;
      }
      return PushRecord(
        value['actor'],
        value['id'],
        value['version'],
        value['optedIn'],
      );
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> write(PushRecord value) async {
    final saved = await (await SharedPreferences.getInstance()).setString(
      key,
      jsonEncode({
        'actor': value.actor,
        'id': value.id,
        'version': value.version,
        'optedIn': value.optedIn,
      }),
    );
    if (!saved) throw StateError('push_preference_not_saved');
  }
}

class FirebasePushDevice implements PushDevice {
  @override
  bool get supported => Platform.isAndroid;
  @override
  Future<bool> permission({bool request = false}) async {
    if (!supported) return false;
    final settings = request
        ? await FirebaseMessaging.instance.requestPermission()
        : await FirebaseMessaging.instance.getNotificationSettings();
    return settings.authorizationStatus == AuthorizationStatus.authorized;
  }

  @override
  Future<String> token() async {
    if (!supported || !await permission()) {
      throw StateError('push_permission_required');
    }
    // Auto-init remains disabled: getToken is called only after explicit opt-in.
    // HTTP v1 backend accepts registration tokens, not the newer FID target.
    // ignore: deprecated_member_use
    final value = await FirebaseMessaging.instance.getToken();
    if (value == null || value.isEmpty) {
      throw StateError('push_token_unavailable');
    }
    return value;
  }

  @override
  Future<void> removeToken() async {
    if (!supported) return;
    await FirebaseMessaging.instance.setAutoInitEnabled(false);
    // Revoke the same HTTP v1 registration token issued by getToken.
    // ignore: deprecated_member_use
    await FirebaseMessaging.instance.deleteToken();
  }
}

class SdkPushBackend implements PushBackend {
  SdkPushBackend(this.api);
  final PushApi api;
  @override
  Future<bool> available() async =>
      (await api.getPushConfiguration()).data?.androidAvailable == true;
  @override
  Future<int> version(String id) async {
    final result = (await api.getMyPushInstallation(installationId: id)).data;
    if (result == null || result.installationId != id) {
      throw StateError('invalid_push_installation');
    }
    return result.version;
  }

  @override
  Future<int> register(
    String id,
    int version,
    String token,
    String language,
  ) async {
    final result = (await api.registerAndroidPush(
      androidPushRegistration: AndroidPushRegistration(
        installationId: id,
        requestId: pushUuid(),
        expectedVersion: version,
        confirmPermission: true,
        language: language == 'ar'
            ? AndroidPushRegistrationLanguageEnum.ar
            : AndroidPushRegistrationLanguageEnum.en,
        token: token,
      ),
    )).data;
    if (result == null || result.installationId != id || !result.enabled) {
      throw StateError('invalid_push_registration');
    }
    return result.version;
  }

  @override
  Future<int> disable(String id, int version) async {
    final result = (await api.disableMyPushInstallation(
      installationId: id,
      pushDisable: PushDisable(
        requestId: pushUuid(),
        expectedVersion: version,
        confirmDisable: true,
      ),
    )).data;
    if (result == null || result.installationId != id || result.enabled) {
      throw StateError('invalid_push_disable');
    }
    return result.version;
  }

  @override
  Future<void> test(String id) async {
    await api.testMyPushInstallation(
      installationId: id,
      pushTest: PushTest(requestId: pushUuid(), confirmTest: true),
    );
  }
}
