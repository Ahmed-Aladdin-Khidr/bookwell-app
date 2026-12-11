import 'package:flutter_test/flutter_test.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:bookwell/email_identity.dart';

void main() {
  test(
    'bridge rejects malformed or oversized credential fields before SDK calls',
    () {
      for (final value in [null, 42, '', 'x' * 129]) {
        expect(
          () => EmailIdentity.text(
            {'password': value},
            'password',
            minimum: 12,
            maximum: 128,
          ),
          throwsA(isA<FirebaseAuthException>()),
        );
      }
      expect(
        EmailIdentity.text(
          {'password': 'a' * 12},
          'password',
          minimum: 12,
          maximum: 128,
        ),
        'a' * 12,
      );
    },
  );
  test('account bridge does not offer role assignment or password export', () {
    expect(EmailIdentity.operations.contains('set_role'), isFalse);
    expect(EmailIdentity.operations.contains('get_password'), isFalse);
    expect(EmailIdentity.operations.contains('reset_password'), isTrue);
  });
}
