import '../../patient_contact/domain/patient_contact.dart';
import '../../notifications/presentation/native_notification_action.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/branding/bookwell_brand.dart';
import '../../../core/analytics/usage_preferences_sheet.dart';
import '../../../core/i18n/app_language.dart';
import '../../auth/data/auth_providers.dart';
import '../../auth/presentation/native_auth_screen.dart';
import '../../ai/presentation/native_ai_entry.dart';
import '../../directory/presentation/native_directory_screen.dart';

/// Public patient entry. A draft is local; authentication and provider disclosure
/// are still required before any AI request. Clinic controls remain separate.
class NativePatientHome extends ConsumerStatefulWidget {
  const NativePatientHome({super.key});
  @override
  ConsumerState<NativePatientHome> createState() => _HomeState();
}

class _HomeState extends ConsumerState<NativePatientHome> {
  final request = TextEditingController();
  final name = TextEditingController(), phone = TextEditingController();
  bool invalidContact = false;
  String? _draftOwner;
  @override
  void initState() {
    super.initState();
    ref.listenManual(authIdentityProvider, (_, next) {
      if (next.isLoading) return;
      final uid = next.asData?.value?.uid;
      if (_draftOwner != null && uid != _draftOwner) {
        request.clear();
        name.clear();
        phone.clear();
        if (mounted) setState(() => invalidContact = false);
      }
      _draftOwner = uid;
    }, fireImmediately: true);
  }

  @override
  void dispose() {
    request.dispose();
    name.dispose();
    phone.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ar = ref.watch(appLanguageProvider) == 'ar';
    String t(String en, String arabic) => ar ? arabic : en;
    void account(bool patient) => Navigator.of(context).push(
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: 'account'),
        builder: (_) => NativeAuthScreen(patientAccess: patient),
      ),
    );
    return Directionality(
      textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        appBar: AppBar(
          title: const BookwellBrand(),
          actions: const [
            NativeNotificationAction(),
            UsageLanguageAction(),
            UsagePrivacyAction(),
          ],
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: TextButton.icon(
              key: const Key('clinic-management-sign-in'),
              icon: const Icon(Icons.business_outlined),
              onPressed: () => account(false),
              label: Text(
                t('Sign in to manage your clinic', 'سجّل الدخول لإدارة عيادتك'),
              ),
            ),
          ),
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        t('YOUR NEXT APPOINTMENT', 'موعدك القادم'),
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: Theme.of(context).colorScheme.primary,
                          letterSpacing: ar ? 0 : 1.6,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        t(
                          'Book with AI.\nStay in control.',
                          'احجز بمساعدة AI.\nالقرار لك.',
                        ),
                        style: Theme.of(context).textTheme.headlineMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        t(
                          'Tell us what you need. Review the choices, then confirm your appointment.',
                          'أخبرنا بما تحتاجه. راجع الخيارات، ثم أكّد موعدك.',
                        ),
                      ),
                      const SizedBox(height: 12),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    Icons.auto_awesome_outlined,
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.primary,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      t(
                                        'Book with AI',
                                        'احجز بمساعدة الذكاء الاصطناعي',
                                      ),
                                      style: Theme.of(
                                        context,
                                      ).textTheme.titleLarge,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              TextField(
                                key: const Key('patient-booking-request'),
                                controller: request,
                                minLines: 1,
                                maxLines: 3,
                                maxLength: 500,
                                decoration: InputDecoration(
                                  labelText: t(
                                    'What are you looking for?',
                                    'ما الموعد الذي تبحث عنه؟',
                                  ),
                                  hintText: t(
                                    'Find a clinic with an available time tomorrow',
                                    'ابحث عن عيادة لديها موعد متاح غدًا',
                                  ),
                                  counterText: '',
                                  alignLabelWithHint: true,
                                ),
                              ),
                              const SizedBox(height: 12),
                              TextField(
                                key: const Key('patient-contact-name'),
                                controller: name,
                                autofillHints: const [AutofillHints.name],
                                maxLength: 100,
                                decoration: InputDecoration(
                                  labelText: t(
                                    'Your name (required)',
                                    'اسمك (مطلوب)',
                                  ),
                                  counterText: '',
                                ),
                              ),
                              const SizedBox(height: 10),
                              TextField(
                                key: const Key('patient-contact-phone'),
                                controller: phone,
                                keyboardType: TextInputType.phone,
                                textDirection: TextDirection.ltr,
                                autofillHints: const [
                                  AutofillHints.telephoneNumber,
                                ],
                                decoration: InputDecoration(
                                  labelText: t(
                                    'Phone with country code (required)',
                                    'الهاتف برمز الدولة (مطلوب)',
                                  ),
                                  hintText: '+12025550100',
                                ),
                              ),
                              if (invalidContact)
                                Text(
                                  t(
                                    'Enter your name and a phone number with country code.',
                                    'أدخل اسمك ورقم هاتفك برمز الدولة.',
                                  ),
                                  key: const Key('patient-contact-error'),
                                  style: TextStyle(
                                    color: Theme.of(context).colorScheme.error,
                                  ),
                                ),
                              const SizedBox(height: 12),
                              FilledButton.icon(
                                key: const Key('open-ai-assistant'),
                                icon: const Icon(Icons.arrow_forward),
                                label: Text(
                                  t('Ask Bookwell AI', 'اسأل مساعد Bookwell'),
                                ),
                                onPressed: () {
                                  final checked = patientContact(
                                    name: name.text,
                                    phone: phone.text,
                                  );
                                  if (checked.contact == null) {
                                    setState(() => invalidContact = true);
                                    return;
                                  }
                                  Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      settings: const RouteSettings(
                                        name: 'ai_assistant',
                                      ),
                                      builder: (_) => NativePatientAiEntry(
                                        initialMessage: request.text.trim(),
                                        contact: checked.contact!,
                                      ),
                                    ),
                                  );
                                },
                              ),
                              const SizedBox(height: 10),
                              Text(
                                t(
                                  'Your contact fields stay private for booking; they are not sent to the AI provider. Provider and privacy details appear before Send. Keep health and contact details out of your message.',
                                  'تبقى حقول الاتصال خاصة للحجز ولا تُرسل لمزوّد الذكاء الاصطناعي. تظهر معلومات المزوّد والخصوصية قبل الإرسال. لا تكتب معلومات صحية أو بيانات اتصال في رسالتك.',
                                ),
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        icon: const Icon(Icons.search),
                        label: Text(t('Browse clinics', 'تصفح العيادات')),
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            settings: const RouteSettings(name: 'directory'),
                            builder: (_) => const NativeDirectoryScreen(),
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () => account(true),
                        child: Text(t('My appointments', 'مواعيدي')),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class NativePatientAiEntry extends ConsumerStatefulWidget {
  const NativePatientAiEntry({
    super.key,
    required this.initialMessage,
    required this.contact,
  });
  final PatientContactDraft contact;
  final String initialMessage;
  @override
  ConsumerState<NativePatientAiEntry> createState() => _PatientAiEntryState();
}

class _PatientAiEntryState extends ConsumerState<NativePatientAiEntry> {
  String? boundUid;
  bool discarded = false;
  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authIdentityProvider);
    final identity = auth.asData?.value;
    if (!auth.isLoading && boundUid != null && identity?.uid != boundUid) {
      discarded = true;
    }
    if (identity?.verified == true) {
      boundUid ??= identity!.uid;
      return NativeAiEntry(
        uid: identity!.uid,
        initialMessage: discarded ? '' : widget.initialMessage,
        contact: discarded ? null : widget.contact,
      );
    }
    return const NativeAuthScreen(patientAccess: true);
  }
}
