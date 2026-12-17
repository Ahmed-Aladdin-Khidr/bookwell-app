import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../domain/public_phones.dart';

/// Only deliberately published clinic contacts; no private account fields.
class ClinicPhoneLinks extends StatelessWidget {
  const ClinicPhoneLinks({
    super.key,
    required this.primary,
    required this.ar,
    this.additional,
  });
  final String primary;
  final Iterable<String>? additional;
  final bool ar;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final phone in publishedClinicPhones(primary, additional))
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: OutlinedButton.icon(
            icon: const Icon(Icons.phone_outlined),
            onPressed: () async {
              var opened = false;
              try {
                opened = await launchUrl(
                  Uri(
                    scheme: 'tel',
                    path: phone.replaceAll(RegExp(r'[^+0-9]'), ''),
                  ),
                  mode: LaunchMode.externalApplication,
                );
              } catch (_) {
                /* safe local feedback below */
              }
              if (!opened && context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      ar
                          ? 'تعذر فتح تطبيق الاتصال. يمكنك نسخ الرقم.'
                          : 'The phone app could not be opened. You can copy the number.',
                    ),
                  ),
                );
              }
            },
            label: SelectableText(phone, textDirection: TextDirection.ltr),
          ),
        ),
    ],
  );
}
