import 'package:bookwell_sdk/bookwell_sdk.dart' as sdk;

sdk.Account syntheticAccount() => sdk.Account(
  user: sdk.User(
    id: 1,
    name: 'Synthetic',
    email: 'qa@example.invalid',
    phone: '',
    language: sdk.UserLanguageEnum.en,
  ),
  clinics: [],
);
