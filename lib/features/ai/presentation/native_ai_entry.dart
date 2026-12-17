import '../../office/presentation/native_office_screen.dart';
import '../../patient_contact/domain/patient_contact.dart';
import '../../patient_contact/presentation/private_contact_gate.dart';
import '../../profile/data/account_provider.dart';
import 'package:bookwell_sdk/bookwell_sdk.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/i18n/app_language.dart';
import '../../../core/network/api_providers.dart';
import '../../auth/data/auth_providers.dart';
import '../../appointments/presentation/native_booking_screen.dart';
import '../data/app_attestation.dart';
import '../data/hosted_ai_gateway.dart';
import 'native_ai_assistant_screen.dart';

class NativeAiAction extends ConsumerWidget {
  const NativeAiAction({
    super.key,
    this.selectedClinicSlug,
    this.clinic,
    this.compact = true,
  });
  final bool compact;
  final String? selectedClinicSlug;
  final ClinicMembership? clinic;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final identity = ref.watch(authIdentityProvider).asData?.value;
    final ar = ref.watch(appLanguageProvider) == 'ar';
    if (identity?.verified != true) return const SizedBox.shrink();
    final button = TextButton.icon(
      key: compact ? null : const Key('open-ai-assistant'),
      icon: const Icon(Icons.auto_awesome_outlined),
      label: Text(ar ? 'مساعد AI' : 'AI assistant'),
      onPressed: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          settings: const RouteSettings(name: 'ai_assistant'),
          builder: (_) => NativeAiEntry(
            uid: identity!.uid,
            selectedClinicSlug: selectedClinicSlug,
            clinic: clinic,
          ),
        ),
      ),
    );
    if (!compact) return button;
    return IconButton(
      key: const Key('open-ai-assistant'),
      tooltip: ar ? 'مساعد AI' : 'AI assistant',
      icon: const Icon(Icons.auto_awesome_outlined),
      onPressed: button.onPressed,
    );
  }
}

class NativeAiEntry extends ConsumerWidget {
  const NativeAiEntry({
    super.key,
    required this.uid,
    this.initialMessage = '',
    this.contact,
    this.selectedClinicSlug,
    this.clinic,
  });
  final String uid;
  final String initialMessage;
  final PatientContactDraft? contact;
  final String? selectedClinicSlug;
  final ClinicMembership? clinic;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final identity = ref.watch(authIdentityProvider).asData?.value;
    final locale = ref.watch(appLanguageProvider);
    if (identity?.uid != uid || identity?.verified != true) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(
          child: Text(
            locale == 'ar'
                ? 'سجّل الدخول بحساب مؤكد لاستخدام المساعد.'
                : 'Sign in with a verified account to use the assistant.',
          ),
        ),
      );
    }
    if (clinic == null && contact == null) {
      return PrivateContactGate(
        key: ValueKey('$uid:$locale:contact'),
        ar: locale == 'ar',
        builder: (draft) => _AiLoader(
          key: ValueKey('$uid:$locale'),
          uid: uid,
          locale: locale,
          contact: draft,
          initialMessage: initialMessage,
          selectedClinicSlug: selectedClinicSlug,
        ),
      );
    }
    return _AiLoader(
      contact: contact,
      key: ValueKey('$uid:$locale:${clinic?.clinicId}'),
      uid: uid,
      initialMessage: initialMessage,
      locale: locale,
      clinic: clinic,
      selectedClinicSlug: selectedClinicSlug,
    );
  }
}

class _AiLoader extends ConsumerStatefulWidget {
  const _AiLoader({
    super.key,
    required this.uid,
    this.initialMessage = '',
    required this.locale,
    this.contact,
    this.clinic,
    this.selectedClinicSlug,
  });
  final PatientContactDraft? contact;
  final String uid, locale;
  final String initialMessage;
  final ClinicMembership? clinic;
  final String? selectedClinicSlug;
  @override
  ConsumerState<_AiLoader> createState() => _LoaderState();
}

class _LoaderState extends ConsumerState<_AiLoader> {
  bool adult = false;
  HostedAiGateway? gateway;
  bool loading = false, failed = false;
  String t(String en, String ar) => widget.locale == 'ar' ? ar : en;
  Future<void> load() async {
    if (loading) return;
    setState(() {
      loading = true;
      failed = false;
    });
    try {
      await ref.read(accountProvider(widget.uid).future);
      if (!mounted) return;
      final next = await HostedAiGateway.create(
        dio: ref.read(clinicApiProvider(widget.uid)).dio,
        readAttestation: AiAppAttestation.token,
        uiLocale: widget.locale,
        role: widget.clinic == null ? 'patient_assistant' : 'clinic_assistant',
        clinicId: widget.clinic?.clinicId,
        selectedClinicSlug: widget.selectedClinicSlug ?? widget.clinic?.slug,
      );
      if (!mounted) return;
      setState(() {
        gateway = next;
        loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        failed = true;
        loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (gateway == null && !loading && !failed) {
      return Directionality(
        textDirection: widget.locale == 'ar'
            ? TextDirection.rtl
            : TextDirection.ltr,
        child: Scaffold(
          appBar: AppBar(title: Text(t('Bookwell AI', 'مساعد Bookwell'))),
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                Text(
                  t(
                    'Booking help, with you in control',
                    'مساعدة في الحجز، والقرار لك',
                  ),
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 16),
                Text(
                  t(
                    'The assistant suggests clinic options and appointment drafts. You can edit, accept or reject. It does not give medical advice or book without your final confirmation.',
                    'يقترح المساعد خيارات العيادات ومسودات المواعيد. يمكنك التعديل والقبول أو الرفض. لا يقدم نصائح طبية ولا يؤكد الحجز دون موافقتك النهائية.',
                  ),
                ),
                CheckboxListTile(
                  value: adult,
                  onChanged: (v) => setState(() => adult = v == true),
                  title: Text(t('I am 18 or older', 'عمري ١٨ عامًا أو أكثر')),
                ),
                FilledButton(
                  onPressed: adult ? load : null,
                  child: Text(
                    t('See provider and privacy', 'عرض المزود والخصوصية'),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }
    if (failed) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              t(
                'The assistant is temporarily unavailable. You can still use the booking screens.',
                'المساعد غير متاح مؤقتًا. يمكنك استخدام شاشات الحجز.',
              ),
            ),
          ),
        ),
      );
    }
    if (loading || gateway == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    return NativeAiAssistantScreen(
      gateway: gateway!,
      initialMessage: widget.initialMessage,
      ar: widget.locale == 'ar',
      onReviewBooking: (slug, slotId) => Navigator.of(context).push(
        MaterialPageRoute<void>(
          settings: const RouteSettings(name: 'booking'),
          builder: (_) => NativeBookingScreen(
            slug: slug,
            slotId: slotId,
            contact: widget.contact,
            contactOwnerUid: widget.uid,
          ),
        ),
      ),
      onReviewSchedule: (clinicId, day) {
        if (widget.clinic?.clinicId != clinicId) return;
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            settings: const RouteSettings(name: 'reception'),
            builder: (_) => NativeOfficeScreen(
              uid: widget.uid,
              clinic: widget.clinic!,
              initialDay: day,
            ),
          ),
        );
      },
    );
  }
}
