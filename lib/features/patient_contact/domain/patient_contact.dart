/// Private input state. Never serialize it into AI messages or telemetry.
class PatientContactDraft {
  const PatientContactDraft({required this.name, required this.phone});
  final String name;
  final String phone;
}

enum PatientContactError {
  nameRequired,
  nameTooLong,
  phoneRequired,
  invalidPhone,
}

String? normalizeContactPhone(String input) {
  final mapped = String.fromCharCodes(
    input.runes.map((code) {
      if (code >= 0xff01 && code <= 0xff5e) return code - 0xfee0;
      if (code >= 0x0660 && code <= 0x0669) return code - 0x0660 + 48;
      if (code >= 0x06f0 && code <= 0x06f9) return code - 0x06f0 + 48;
      return code;
    }),
  ).replaceAll(RegExp(r'[\s()\-\u2010-\u2015]', unicode: true), '');
  return RegExp(r'^\+[1-9][0-9]{6,14}$').hasMatch(mapped) ? mapped : null;
}

({PatientContactDraft? contact, PatientContactError? error}) patientContact({
  required String name,
  required String phone,
}) {
  final trimmed = name.trim();
  if (trimmed.isEmpty) {
    return (contact: null, error: PatientContactError.nameRequired);
  }
  if (trimmed.runes.length > 100) {
    return (contact: null, error: PatientContactError.nameTooLong);
  }
  if (phone.trim().isEmpty) {
    return (contact: null, error: PatientContactError.phoneRequired);
  }
  final normalized = normalizeContactPhone(phone);
  return normalized == null
      ? (contact: null, error: PatientContactError.invalidPhone)
      : (
          contact: PatientContactDraft(name: trimmed, phone: normalized),
          error: null,
        );
}
