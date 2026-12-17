import 'package:flutter_test/flutter_test.dart';
import 'package:bookwell/features/patient_contact/domain/patient_contact.dart';

void main() {
  for (final input in [
    ' +1 (202) 555-0100 ',
    '+١٢٠٢٥٥٥٠١٠٠',
    '+۱۲۰۲۵۵۵۰۱۰۰',
    '＋１２０２５５５０１００',
  ]) {
    test(
      'normalizes localized international contact: $input',
      () => expect(normalizeContactPhone(input), '+12025550100'),
    );
  }
  for (final input in [
    '',
    '01012345678',
    '+02025550100',
    '+1',
    '+1202555010012345',
    '+1202CALLME',
    'tel:+12025550100',
    '+12025550100x2',
  ]) {
    test(
      'rejects incomplete or non-phone contact: $input',
      () => expect(normalizeContactPhone(input), isNull),
    );
  }
  test('name and phone are required and names remain bounded', () {
    final result = patientContact(
      name: '  Synthetic patient  ',
      phone: '+1 (202) 555-0100',
    );
    expect(result.contact?.name, 'Synthetic patient');
    expect(result.contact?.phone, '+12025550100');
    expect(result.error, isNull);
    expect(
      patientContact(name: ' ', phone: '+12025550100').error,
      PatientContactError.nameRequired,
    );
    expect(
      patientContact(
        name: List.filled(101, 'x').join(),
        phone: '+12025550100',
      ).error,
      PatientContactError.nameTooLong,
    );
    expect(
      patientContact(name: 'Synthetic', phone: ' ').error,
      PatientContactError.phoneRequired,
    );
    expect(
      patientContact(name: 'Synthetic', phone: 'local').error,
      PatientContactError.invalidPhone,
    );
  });
}
