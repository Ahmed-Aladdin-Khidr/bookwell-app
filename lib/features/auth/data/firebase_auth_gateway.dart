import 'dart:convert';
import 'dart:io';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'auth_gateway.dart';

class FirebaseAuthGateway implements AuthGateway {
  FirebaseAuthGateway._(this.auth);
  final FirebaseAuth auth;
  static Future<AuthGateway> create() async {
    final config =
        jsonDecode(await rootBundle.loadString('assets/firebase-public.json'))
            as Map<String, dynamic>;
    if (config['projectId'] != 'bookwell-77703') {
      throw StateError('invalid_identity_project');
    }
    final options = FirebaseOptions(
      apiKey:
          (Platform.isIOS ? config['iosApiKey'] : config['androidApiKey'])
              as String? ??
          config['apiKey'] as String,
      appId:
          (Platform.isIOS ? config['iosAppId'] : config['androidAppId'])
              as String,
      messagingSenderId: config['messagingSenderId'] as String,
      projectId: 'bookwell-77703',
      iosClientId: Platform.isIOS ? config['iosClientId'] as String? : null,
      iosBundleId: Platform.isIOS ? 'com.aladdinpop.bookwell' : null,
    );
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(options: options);
    } else if (Firebase.app().options.projectId != options.projectId ||
        Firebase.app().options.appId != options.appId) {
      throw StateError('invalid_identity_configuration');
    }
    await GoogleSignIn.instance.initialize(
      clientId: Platform.isIOS ? config['iosClientId'] as String? : null,
      serverClientId: config['googleWebClientId'] as String,
    );
    return FirebaseAuthGateway._(FirebaseAuth.instance);
  }

  AuthIdentity? _identity(User? user) => user == null
      ? null
      : AuthIdentity(uid: user.uid, verified: user.emailVerified);
  @override
  Stream<AuthIdentity?> get identities => auth.userChanges().map(_identity);
  @override
  Future<void> google() async {
    final account = await GoogleSignIn.instance.authenticate();
    await auth.signInWithCredential(
      GoogleAuthProvider.credential(idToken: account.authentication.idToken),
    );
  }

  @override
  Future<void> signIn(String email, String password) async {
    await auth.signInWithEmailAndPassword(email: email, password: password);
  }

  @override
  Future<void> signUp(String email, String password) async {
    await auth.createUserWithEmailAndPassword(email: email, password: password);
    await verify();
  }

  @override
  Future<void> recover(String email) async {
    try {
      await auth.sendPasswordResetEmail(email: email);
    } on FirebaseAuthException catch (error) {
      if (error.code != 'user-not-found') rethrow;
    }
  }

  @override
  Future<void> verify() async {
    final user = auth.currentUser;
    if (user == null) throw StateError('sign_in_required');
    await user.sendEmailVerification();
  }

  @override
  Future<AuthIdentity?> refresh() async {
    await auth.currentUser?.reload();
    await auth.currentUser?.getIdToken(true);
    return _identity(auth.currentUser);
  }

  @override
  Future<void> signOut() async {
    await auth.signOut();
    await GoogleSignIn.instance.signOut();
  }
}
