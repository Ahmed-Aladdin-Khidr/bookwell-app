String publicPhoneDigits(String value) => String.fromCharCodes(
  value.runes.map((code) {
    if (code >= 0xff01 && code <= 0xff5e) return code - 0xfee0;
    if (code >= 0x0660 && code <= 0x0669) return code - 0x0660 + 48;
    if (code >= 0x06f0 && code <= 0x06f9) return code - 0x06f0 + 48;
    return code;
  }),
).trim();
bool validPublicPhone(String value, {bool allowEmpty = true}) {
  final phone = publicPhoneDigits(value);
  return phone.isEmpty
      ? allowEmpty
      : phone.length <= 30 &&
            RegExp(r'^(?=.*[0-9])[0-9+() .-]+$').hasMatch(phone);
}

List<String> additionalClinicPhones(
  String primary,
  Iterable<String> additional,
) {
  final seen = <String>{
    publicPhoneDigits(primary).replaceAll(RegExp(r'[^0-9]'), ''),
  };
  return additional.map(publicPhoneDigits).where((phone) {
    final key = phone.replaceAll(RegExp(r'[^0-9]'), '');
    if (phone.isEmpty || key.isEmpty || seen.contains(key)) return false;
    seen.add(key);
    return true;
  }).toList();
}

List<String> publishedClinicPhones(
  String primary,
  Iterable<String>? additional,
) {
  final first = publicPhoneDigits(primary);
  return [
    if (first.isNotEmpty && validPublicPhone(first)) first,
    ...additionalClinicPhones(
      first,
      additional ?? const [],
    ).where((phone) => validPublicPhone(phone)),
  ];
}
