import 'package:flutter/material.dart';
import '../domain/patient_contact.dart';

/// Contact is local widget state, never a provider request or analytics payload.
class PrivateContactGate extends StatefulWidget {
  const PrivateContactGate({
    super.key,
    required this.ar,
    required this.builder,
  });
  final bool ar;
  final Widget Function(PatientContactDraft) builder;
  @override
  State<PrivateContactGate> createState() => _ContactGateState();
}

class _ContactGateState extends State<PrivateContactGate> {
  final name = TextEditingController(), phone = TextEditingController();
  PatientContactDraft? contact;
  bool invalid = false;
  String t(String en, String ar) => widget.ar ? ar : en;
  @override
  void dispose() {
    name.dispose();
    phone.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (contact != null) return widget.builder(contact!);
    return Directionality(
      textDirection: widget.ar ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        appBar: AppBar(),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Text(
                t('Your contact stays private.', 'بيانات اتصالك تبقى خاصة.'),
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 12),
              Text(
                t(
                  'Required for your booking review. These fields are not sent to the AI provider. No SMS verification during early access.',
                  'مطلوبة لمراجعة حجزك. لا تُرسل هذه الحقول لمزوّد الذكاء الاصطناعي. لا تحقق برسالة نصية في الوصول المبكر.',
                ),
              ),
              const SizedBox(height: 20),
              TextField(
                key: const Key('patient-contact-name'),
                controller: name,
                autofillHints: const [AutofillHints.name],
                maxLength: 100,
                decoration: InputDecoration(
                  labelText: t('Your name (required)', 'اسمك (مطلوب)'),
                ),
              ),
              TextField(
                key: const Key('patient-contact-phone'),
                controller: phone,
                keyboardType: TextInputType.phone,
                textDirection: TextDirection.ltr,
                autofillHints: const [AutofillHints.telephoneNumber],
                decoration: InputDecoration(
                  labelText: t(
                    'Phone with country code (required)',
                    'الهاتف برمز الدولة (مطلوب)',
                  ),
                  hintText: '+12025550100',
                ),
              ),
              if (invalid)
                Text(
                  t(
                    'Enter your name and phone with country code.',
                    'أدخل اسمك ورقم هاتفك برمز الدولة.',
                  ),
                  key: const Key('patient-contact-error'),
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              const SizedBox(height: 20),
              FilledButton(
                key: const Key('continue-private-contact'),
                onPressed: () {
                  final checked = patientContact(
                    name: name.text,
                    phone: phone.text,
                  );
                  setState(() {
                    invalid = checked.contact == null;
                    contact = checked.contact;
                  });
                },
                child: Text(
                  t('Continue with Bookwell AI', 'تابع مع مساعد Bookwell'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
