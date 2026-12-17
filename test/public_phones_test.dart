import 'package:bookwell/features/directory/domain/public_phones.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('published phones normalize Arabic digits and deduplicate contacts', () {
    expect(
      publishedClinicPhones('+٢٠ ۱۲۳', {'+20 123', '+20 456', '+٢٠ ٤٥٦'}),
      ['+20 123', '+20 456'],
    );
  });
  test(
    'legacy and extra-only profiles work and invalid published values are hidden',
    () {
      expect(publishedClinicPhones('', null), isEmpty);
      expect(publishedClinicPhones('', {'+20 456', 'invalid'}), ['+20 456']);
    },
  );
}
