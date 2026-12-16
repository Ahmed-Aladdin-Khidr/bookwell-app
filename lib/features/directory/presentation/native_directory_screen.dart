import '../../ai/presentation/native_ai_entry.dart';
import '../../queue/presentation/native_queue_screen.dart';
import '../../availability/presentation/native_availability_screen.dart';
import '../../../core/analytics/native_usage_actions.dart';
import '../../../core/analytics/usage_preferences_sheet.dart';
import 'package:bookwell_sdk/bookwell_sdk.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/branding/bookwell_brand.dart';
import '../../../core/i18n/app_language.dart';
import '../data/directory_providers.dart';

String directoryText(bool ar, String fallback, String translated) =>
    ar && translated.trim().isNotEmpty ? translated : fallback;

class NativeDirectoryScreen extends ConsumerStatefulWidget {
  const NativeDirectoryScreen({super.key});
  @override
  ConsumerState<NativeDirectoryScreen> createState() =>
      _NativeDirectoryScreenState();
}

class _NativeDirectoryScreenState extends ConsumerState<NativeDirectoryScreen> {
  final _specialty = TextEditingController(),
      _location = TextEditingController();
  String _activeSpecialty = '', _activeLocation = '';
  int _after = 0;
  final _previous = <int>[];
  @override
  void dispose() {
    _specialty.dispose();
    _location.dispose();
    super.dispose();
  }

  void _apply({bool clear = false}) {
    final finish = startNativeAction(
      ref,
      UsageEventScreenEnum.clinicDirectory,
      UsageEventActionEnum.filterClinics,
    );
    FocusManager.instance.primaryFocus?.unfocus();
    if (clear) {
      _specialty.clear();
      _location.clear();
    }
    setState(() {
      _activeSpecialty = _specialty.text.trim();
      _activeLocation = _location.text.trim();
      _after = 0;
      _previous.clear();
    });
    finish(UsageEventOutcomeEnum.success);
  }

  @override
  Widget build(BuildContext context) {
    final ar = ref.watch(appLanguageProvider) == 'ar';
    String t(String en, String arabic) => ar ? arabic : en;
    final provider = publicClinicsProvider(
      specialty: _activeSpecialty,
      location: _activeLocation,
      after: _after,
    );
    final listing = ref.watch(provider);
    return Directionality(
      textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        appBar: AppBar(
          title: const BookwellBrand(),
          actions: const [
            NativeAiAction(),
            UsageLanguageAction(),
            UsagePrivacyAction(),
          ],
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
                children: [
                  Text(
                    t('Find a clinic', 'ابحث عن عيادة'),
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    t(
                      'Explore clinics that have chosen to share a public profile.',
                      'تصفح العيادات التي اختارت نشر ملف عام.',
                    ),
                  ),
                  const SizedBox(height: 16),
                  Card(
                    child: ExpansionTile(
                      title: Text(t('Filter clinics', 'تصفية العيادات')),
                      childrenPadding: const EdgeInsets.all(16),
                      children: [
                        TextField(
                          controller: _specialty,
                          maxLength: 80,
                          decoration: InputDecoration(
                            labelText: t('Specialty', 'التخصص'),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _location,
                          maxLength: 160,
                          textInputAction: TextInputAction.search,
                          onSubmitted: (_) => _apply(),
                          decoration: InputDecoration(
                            labelText: t('City or area', 'المدينة أو المنطقة'),
                          ),
                        ),
                        const SizedBox(height: 12),
                        FilledButton(
                          onPressed: _apply,
                          child: Text(t('Apply filters', 'تطبيق التصفية')),
                        ),
                        TextButton(
                          onPressed: () => _apply(clear: true),
                          child: Text(t('Clear filters', 'مسح التصفية')),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  listing.when(
                    loading: () => Semantics(
                      label: t('Loading clinics', 'جارٍ تحميل العيادات'),
                      child: const Center(child: CircularProgressIndicator()),
                    ),
                    error: (_, _) => _DirectoryNotice(
                      message: t(
                        'Clinics could not be loaded. Check your connection and try again.',
                        'تعذر تحميل العيادات. تحقق من اتصالك وحاول مجددًا.',
                      ),
                      retry: () => ref.invalidate(provider),
                      retryLabel: t('Try again', 'حاول مجددًا'),
                    ),
                    data: (page) => Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (page.clinics.isEmpty)
                          Text(
                            t(
                              _activeSpecialty.isNotEmpty ||
                                      _activeLocation.isNotEmpty
                                  ? 'No clinics match these filters.'
                                  : 'No clinics have published a profile yet.',
                              _activeSpecialty.isNotEmpty ||
                                      _activeLocation.isNotEmpty
                                  ? 'لا توجد عيادات تطابق هذه التصفية.'
                                  : 'لم تنشر أي عيادة ملفًا عامًا بعد.',
                            ),
                          ),
                        for (final clinic in page.clinics)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: _ClinicCard(clinic: clinic, ar: ar),
                          ),
                        if (_previous.isNotEmpty)
                          OutlinedButton(
                            onPressed: () =>
                                setState(() => _after = _previous.removeLast()),
                            child: Text(
                              t('Previous clinics', 'العيادات السابقة'),
                            ),
                          ),
                        if (page.nextAfter != null && page.nextAfter! > _after)
                          Padding(
                            padding: const EdgeInsets.only(top: 12),
                            child: FilledButton(
                              onPressed: () {
                                final finish = startNativeAction(
                                  ref,
                                  UsageEventScreenEnum.clinicDirectory,
                                  UsageEventActionEnum.loadMoreClinics,
                                );
                                setState(() {
                                  _previous.add(_after);
                                  _after = page.nextAfter!;
                                });
                                finish(UsageEventOutcomeEnum.success);
                              },
                              child: Text(
                                t('More clinics', 'المزيد من العيادات'),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ClinicCard extends StatelessWidget {
  const _ClinicCard({required this.clinic, required this.ar});
  final PublicClinicSummary clinic;
  final bool ar;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            directoryText(ar, clinic.name, clinic.nameAr),
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          Text(directoryText(ar, clinic.specialty, clinic.specialtyAr)),
          const SizedBox(height: 8),
          Text(directoryText(ar, clinic.location, clinic.locationAr)),
          const SizedBox(height: 16),
          OutlinedButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                settings: const RouteSettings(name: 'clinic_profile'),
                builder: (_) => NativePublicClinicScreen(slug: clinic.slug),
              ),
            ),
            child: Text(ar ? 'عرض العيادة' : 'View clinic'),
          ),
        ],
      ),
    ),
  );
}

class NativePublicClinicScreen extends ConsumerWidget {
  const NativePublicClinicScreen({required this.slug, super.key});
  final String slug;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ar = ref.watch(appLanguageProvider) == 'ar',
        provider = publicClinicProvider(slug);
    String t(String en, String arabic) => ar ? arabic : en;
    return Directionality(
      textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        appBar: AppBar(
          title: const BookwellBrand(),
          actions: [
            NativeAiAction(selectedClinicSlug: slug),
            const UsageLanguageAction(),
            const UsagePrivacyAction(),
          ],
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: ref
                    .watch(provider)
                    .when(
                      loading: () =>
                          const Center(child: CircularProgressIndicator()),
                      error: (error, _) => _DirectoryNotice(
                        message:
                            error is DioException &&
                                error.response?.statusCode == 404
                            ? t(
                                'This clinic profile is no longer available.',
                                'لم يعد ملف هذه العيادة متاحًا.',
                              )
                            : t(
                                'This profile could not be loaded. Please try again.',
                                'تعذر تحميل الملف. حاول مجددًا.',
                              ),
                        retry: () => ref.invalidate(provider),
                        retryLabel: t('Try again', 'حاول مجددًا'),
                      ),
                      data: (clinic) {
                        final p = clinic.profile;
                        final description = directoryText(
                          ar,
                          p.description,
                          p.descriptionAr,
                        );
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              directoryText(ar, p.name, p.nameAr),
                              style: Theme.of(context).textTheme.headlineMedium,
                            ),
                            const SizedBox(height: 16),
                            Text(directoryText(ar, p.specialty, p.specialtyAr)),
                            const SizedBox(height: 12),
                            Text(directoryText(ar, p.location, p.locationAr)),
                            const SizedBox(height: 16),
                            OutlinedButton(
                              onPressed: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  settings: const RouteSettings(
                                    name: 'public_availability',
                                  ),
                                  builder: (_) =>
                                      NativePublicAvailabilityScreen(
                                        clinic: clinic,
                                      ),
                                ),
                              ),
                              child: Text(
                                t(
                                  'Available appointment times',
                                  'أوقات المواعيد المتاحة',
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            OutlinedButton(
                              onPressed: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  settings: const RouteSettings(
                                    name: 'public_queue',
                                  ),
                                  builder: (_) =>
                                      NativePublicQueueScreen(clinic: clinic),
                                ),
                              ),
                              child: Text(
                                t('At the clinic now', 'في العيادة الآن'),
                              ),
                            ),
                            if (description.isNotEmpty) ...[
                              const SizedBox(height: 24),
                              Text(description),
                            ],
                            if (p.publicPhone.isNotEmpty) ...[
                              const SizedBox(height: 16),
                              _PublicContact(
                                value: p.publicPhone,
                                uri: Uri(
                                  scheme: 'tel',
                                  path: p.publicPhone.replaceAll(
                                    RegExp(r'[^+0-9]'),
                                    '',
                                  ),
                                ),
                                ar: ar,
                              ),
                            ],
                            if (p.publicEmail.isNotEmpty) ...[
                              const SizedBox(height: 12),
                              _PublicContact(
                                value: p.publicEmail,
                                uri: Uri(scheme: 'mailto', path: p.publicEmail),
                                ar: ar,
                              ),
                            ],
                          ],
                        );
                      },
                    ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PublicContact extends StatelessWidget {
  const _PublicContact({
    required this.value,
    required this.uri,
    required this.ar,
  });
  final String value;
  final Uri uri;
  final bool ar;
  @override
  Widget build(BuildContext context) => OutlinedButton(
    onPressed: () async {
      bool opened = false;
      try {
        opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      } catch (_) {
        /* show only safe user feedback */
      }
      if (!opened && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              ar
                  ? 'تعذر فتح تطبيق الاتصال. يمكنك نسخ التفاصيل.'
                  : 'The contact app could not be opened. You can copy these details.',
            ),
          ),
        );
      }
    },
    child: SelectableText(value, textDirection: TextDirection.ltr),
  );
}

class _DirectoryNotice extends StatelessWidget {
  const _DirectoryNotice({
    required this.message,
    required this.retry,
    required this.retryLabel,
  });
  final String message, retryLabel;
  final VoidCallback retry;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(message),
      const SizedBox(height: 16),
      OutlinedButton(onPressed: retry, child: Text(retryLabel)),
    ],
  );
}
