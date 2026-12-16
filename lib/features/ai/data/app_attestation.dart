import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:flutter/foundation.dart';

/// Initialized only for AI. Signup and existing booking do not depend on it.
/// Debug providers are compile-time excluded from release builds; debug tokens
/// must be registered manually in the owned Firebase project, never in source.
class AiAppAttestation {
  static Future<void>? _activation;
  static Future<String> token() async {
    await (_activation ??= FirebaseAppCheck.instance.activate(
      providerAndroid: kDebugMode
          ? const AndroidDebugProvider()
          : const AndroidPlayIntegrityProvider(),
      providerApple: kDebugMode
          ? const AppleDebugProvider()
          : const AppleAppAttestWithDeviceCheckFallbackProvider(),
    ));
    final value = await FirebaseAppCheck.instance.getToken();
    if (value == null || value.isEmpty) {
      throw StateError('ai_client_verification_required');
    }
    return value;
  }
}
