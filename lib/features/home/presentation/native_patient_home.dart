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
  @override
  void dispose() {
    request.dispose();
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
                          'A little help.\nAn easier booking.',
                          'مساعدة بسيطة.\nوحجز أسهل.',
                        ),
                        style: Theme.of(context).textTheme.headlineLarge
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        t(
                          'Tell us what you need. Review the choices, then confirm your appointment.',
                          'أخبرنا بما تحتاجه. راجع الخيارات، ثم أكّد موعدك.',
                        ),
                      ),
                      const SizedBox(height: 24),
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
                                minLines: 2,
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
                              FilledButton.icon(
                                key: const Key('open-ai-assistant'),
                                icon: const Icon(Icons.arrow_forward),
                                label: Text(
                                  t('Ask Bookwell AI', 'اسأل مساعد Bookwell'),
                                ),
                                onPressed: () => Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    settings: const RouteSettings(
                                      name: 'ai_assistant',
                                    ),
                                    builder: (_) => NativePatientAiEntry(
                                      initialMessage: request.text.trim(),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 10),
                              Text(
                                t(
                                  'You review every suggestion. Provider and privacy details appear before sending. Keep health and contact details out of your request.',
                                  'تراجع كل اقتراح بنفسك. تظهر معلومات المزوّد والخصوصية قبل الإرسال. لا تكتب معلومات صحية أو بيانات اتصال.',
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

class NativePatientAiEntry extends ConsumerWidget {
  const NativePatientAiEntry({super.key, required this.initialMessage});
  final String initialMessage;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final identity = ref.watch(authIdentityProvider).asData?.value;
    if (identity?.verified == true) {
      return NativeAiEntry(uid: identity!.uid, initialMessage: initialMessage);
    }
    return const NativeAuthScreen(patientAccess: true);
  }
}
