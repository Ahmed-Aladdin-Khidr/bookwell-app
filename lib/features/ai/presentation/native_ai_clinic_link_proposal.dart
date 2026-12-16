import 'package:flutter/material.dart';
import '../../directory/data/clinic_campaign_link.dart';
import '../data/ai_gateway.dart';

class NativeAiClinicLinkProposal extends StatefulWidget {
  const NativeAiClinicLinkProposal({
    super.key,
    required this.view,
    required this.ar,
    required this.onReject,
    required this.onAccept,
  });
  final AiClinicLinkSelection view;
  final bool ar;
  final VoidCallback onReject;
  final Future<void> Function(String)? onAccept;
  @override
  State<NativeAiClinicLinkProposal> createState() => _LinkProposalState();
}

class _LinkProposalState extends State<NativeAiClinicLinkProposal> {
  late String language = widget.view.language;
  bool busy = false, done = false;
  String? error;
  String t(String en, String ar) => widget.ar ? ar : en;
  Future<void> copy() async {
    if (busy || done || widget.onAccept == null) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.onAccept!(language);
      if (mounted) setState(() => done = true);
    } catch (_) {
      if (mounted) {
        setState(
          () => error = t(
            'The clinic link could not be verified. Check that the profile is published.',
            'تعذر التحقق من رابط العيادة. تأكد من نشر الملف العام.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final clinic = widget.view.clinic,
        name = widget.ar && clinic.profile.nameAr.trim().isNotEmpty
            ? clinic.profile.nameAr
            : clinic.profile.name;
    final uri = ClinicCampaignTarget.forClinic(
      clinic.slug,
      arabic: language == 'ar',
    ).uri;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              t('Share this clinic', 'شارك هذه العيادة'),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            Text(name),
            const SizedBox(height: 8),
            Text(t('Link language', 'لغة الرابط')),
            Wrap(
              spacing: 8,
              children: [
                for (final lang in ['en', 'ar'])
                  ChoiceChip(
                    label: Text(lang == 'ar' ? 'العربية' : 'English'),
                    selected: language == lang,
                    onSelected: busy || done
                        ? null
                        : (_) => setState(() => language = lang),
                  ),
              ],
            ),
            SelectableText(uri.toString(), textDirection: TextDirection.ltr),
            Text(
              t(
                'Opens the installed app, with a download page when it is not installed. The public profile is checked again before copying.',
                'يفتح التطبيق عند تثبيته، أو صفحة التنزيل عند عدم تثبيته. نتحقق من الملف العام مجددًا قبل النسخ.',
              ),
            ),
            if (error != null) Text(error!),
            if (done)
              Text(
                t('Clinic link copied', 'تم نسخ رابط العيادة'),
                key: const Key('ai-link-copied'),
              )
            else
              FilledButton(
                key: const Key('ai-accept-clinic-link'),
                onPressed: busy || widget.onAccept == null ? null : copy,
                child: Text(
                  busy
                      ? t('Verifying…', 'جارٍ التحقق…')
                      : t('Accept and copy link', 'قبول ونسخ الرابط'),
                ),
              ),
            OutlinedButton(
              onPressed: busy ? null : widget.onReject,
              child: Text(t('Reject suggestion', 'رفض الاقتراح')),
            ),
          ],
        ),
      ),
    );
  }
}
