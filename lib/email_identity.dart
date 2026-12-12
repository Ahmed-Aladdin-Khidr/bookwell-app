import 'package:firebase_auth/firebase_auth.dart';

/// Account operations use Firebase directly; passwords never reach WordPress.
class EmailIdentity {
  static const operations = {
    'email_sign_in',
    'email_sign_up',
    'reset_password',
    'user',
    'verify_email',
    'update_profile',
    'update_email',
    'delete_account',
  };

  static String text(
    Map<String, dynamic> data,
    String key, {
    int minimum = 1,
    int maximum = 254,
  }) {
    final value = data[key];
    if (value is! String || value.length < minimum || value.length > maximum) {
      throw FirebaseAuthException(code: 'invalid-argument');
    }
    return value;
  }

  // Firebase's reset handler can set passwords longer than signup's UI limit.
  static String signInPassword(Map<String, dynamic> data) =>
      text(data, 'password', maximum: 4096);

  static Future<Map<String, dynamic>> handle(
    String operation,
    Map<String, dynamic> data,
    String language,
  ) async {
    if (!operations.contains(operation)) {
      throw FirebaseAuthException(code: 'invalid-argument');
    }
    final auth = FirebaseAuth.instance;
    await auth.setLanguageCode(language);
    if (operation == 'email_sign_in') {
      await auth.signInWithEmailAndPassword(
        email: text(data, 'email').trim(),
        password: signInPassword(data),
      );
    } else if (operation == 'email_sign_up') {
      final name = text(data, 'name', maximum: 100).trim();
      if (name.isEmpty) throw FirebaseAuthException(code: 'invalid-argument');
      final result = await auth.createUserWithEmailAndPassword(
        email: text(data, 'email').trim(),
        password: text(data, 'password', minimum: 12, maximum: 128),
      );
      await result.user!.updateDisplayName(name);
      await result.user!.sendEmailVerification();
    } else if (operation == 'reset_password') {
      try {
        await auth.sendPasswordResetEmail(email: text(data, 'email').trim());
      } on FirebaseAuthException catch (error) {
        // A reset response must not disclose whether an email has an account.
        if (error.code != 'user-not-found') rethrow;
      }
    } else {
      final user = auth.currentUser;
      if (operation == 'user') {
        if (user == null) return {'user': null};
        if (data['refresh'] == true) {
          await user.reload();
          await auth.currentUser?.getIdToken(true);
        }
        final current = auth.currentUser;
        return {
          'user': current == null
              ? null
              : {
                  'email': current.email,
                  'name': current.displayName,
                  'emailVerified': current.emailVerified,
                  'providers': current.providerData
                      .map((p) => p.providerId)
                      .toList(),
                },
        };
      }
      if (user == null) throw FirebaseAuthException(code: 'user-not-found');
      if (operation == 'verify_email') {
        await user.sendEmailVerification();
      } else if (operation == 'update_profile') {
        final name = text(data, 'name', maximum: 100).trim();
        if (name.isEmpty) throw FirebaseAuthException(code: 'invalid-argument');
        await user.updateDisplayName(name);
      } else if (operation == 'update_email') {
        await user.verifyBeforeUpdateEmail(text(data, 'email').trim());
      } else if (operation == 'delete_account') {
        await user.delete();
      }
    }
    return {'ok': true};
  }
}
