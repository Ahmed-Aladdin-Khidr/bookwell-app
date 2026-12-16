import 'package:bookwell_sdk/bookwell_sdk.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../app_policy.dart';

Uri clinicPublicLink(String slug, {required bool arabic}) {
  if (!RegExp(
    r'^clinic-[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
  ).hasMatch(slug)) {
    throw const FormatException('invalid_clinic');
  }
  return Uri.https(
    AppPolicy.host,
    '${arabic ? '/ar/app/' : '/app/'}clinics/$slug/',
  );
}

/// Copies a public destination only after a fresh published-profile read. This
/// does not send a message, publish a campaign or promise campaign attribution.
class NativeClinicLinkPanel extends StatefulWidget {
  const NativeClinicLinkPanel({
    super.key,
    required this.slug,
    required this.ar,
    required this.canCopy,
    required this.loadPublished,
  });
  final String slug;
  final bool ar;
  final bool Function() canCopy;
  final Future<PublicClinic> Function() loadPublished;
  @override
  State<NativeClinicLinkPanel> createState() => _LinkState();
}

class _LinkState extends State<NativeClinicLinkPanel> {
  bool busy = false;
  String? status;
  String t(String en, String ar) => widget.ar ? ar : en;
  Future<void> copy() async {
    if (busy || !widget.canCopy()) return;
    final slug = widget.slug, ar = widget.ar;
    setState(() {
      busy = true;
      status = null;
    });
    try {
      final uri = clinicPublicLink(slug, arabic: ar);
      final current = await widget.loadPublished();
      if (!mounted ||
          widget.slug != slug ||
          widget.ar != ar ||
          !widget.canCopy()) {
        return;
      }
      if (current.slug != slug) {
        throw const FormatException('public_clinic_changed');
      }
      await Clipboard.setData(ClipboardData(text: uri.toString()));
      if (mounted) {
        setState(
          () => status = t(
            'Clinic link copied. Use it in your campaigns.',
            'تم نسخ رابط العيادة. استخدمه في حملاتك.',
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => status = t(
            'The public clinic link could not be verified. Check that your profile is published and try again.',
            'تعذر التحقق من رابط العيادة العام. تأكد من نشر الملف ثم حاول مجددًا.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            t('Share your clinic', 'شارك عيادتك'),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Text(
            t(
              'Send people straight to your published clinic profile and available appointments.',
              'وجّه الزوار مباشرة إلى ملف عيادتك المنشور والمواعيد المتاحة.',
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            key: const Key('copy-clinic-link'),
            onPressed: busy ? null : copy,
            icon: const Icon(Icons.copy_outlined),
            label: Text(
              busy
                  ? t('Checking link…', 'جارٍ التحقق…')
                  : t('Copy clinic link', 'نسخ رابط العيادة'),
            ),
          ),
          if (status != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(status!, key: const Key('clinic-link-status')),
            ),
        ],
      ),
    ),
  );
}
