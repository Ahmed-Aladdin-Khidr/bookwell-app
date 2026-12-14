import 'dart:io';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

/// Native delivery signals only. Tokens and message payloads never reach the UI.
abstract interface class PushLifecycleSource {
  bool get supported;
  String? get currentActor;
  Stream<void> get tokenRefresh;
  Stream<void> get foreground;
  Stream<void> get opened;
  Future<bool> initialMessage();
}

class FirebasePushLifecycleSource implements PushLifecycleSource {
  @override
  bool get supported => Platform.isAndroid;
  @override
  String? get currentActor => FirebaseAuth.instance.currentUser?.uid;
  @override
  // HTTP v1 backend uses registration tokens; FID delivery is a separate contract.
  Stream<void> get tokenRefresh =>
      // ignore: deprecated_member_use
      FirebaseMessaging.instance.onTokenRefresh.map((_) {});
  @override
  Stream<void> get foreground => FirebaseMessaging.onMessage.map((_) {});
  @override
  Stream<void> get opened => FirebaseMessaging.onMessageOpenedApp.map((_) {});
  @override
  Future<bool> initialMessage() async =>
      await FirebaseMessaging.instance.getInitialMessage() != null;
}
