import '../domain/public_phones.dart';
export '../domain/public_phones.dart' show publicPhoneDigits;
import '../../../core/analytics/native_usage_actions.dart';
import '../../../core/analytics/usage_preferences_sheet.dart';
import 'package:bookwell_sdk/bookwell_sdk.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/branding/bookwell_brand.dart';
import '../../../core/i18n/app_language.dart';
import '../../../core/network/api_providers.dart';
import '../../auth/data/auth_providers.dart';
import '../data/publication_provider.dart';
import 'native_directory_screen.dart';
import 'native_clinic_link_panel.dart';
import '../data/directory_providers.dart';

class NativePublicationScreen extends ConsumerWidget {
  const NativePublicationScreen({
    required this.uid,
    required this.clinicId,
    required this.slug,
    super.key,
  });
  final String uid, slug;
  final int clinicId;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ar = ref.watch(appLanguageProvider) == 'ar',
        identity = ref.watch(authIdentityProvider).asData?.value;
    String t(String en, String arabic) => ar ? arabic : en;
    final allowed = identity?.uid == uid && identity?.verified == true;
    final provider = clinicPublicationProvider(uid, clinicId);
    return Directionality(
      textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        appBar: AppBar(
          title: const BookwellBrand(),
          actions: const [UsageLanguageAction(), UsagePrivacyAction()],
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: !allowed
                  ? Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        t(
                          'Sign in again to manage your public profile.',
                          'سجّل الدخول مجددًا لإدارة الملف العام.',
                        ),
                      ),
                    )
                  : ref
                        .watch(provider)
                        .when(
                          loading: () =>
                              const Center(child: CircularProgressIndicator()),
                          error: (_, _) => Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  t(
                                    'These settings could not be loaded. Check your clinic access or try again.',
                                    'تعذر تحميل الإعدادات. تحقق من وصولك للعيادة أو حاول مجددًا.',
                                  ),
                                ),
                                const SizedBox(height: 16),
                                OutlinedButton(
                                  onPressed: () => ref.invalidate(provider),
                                  child: Text(t('Try again', 'حاول مجددًا')),
                                ),
                              ],
                            ),
                          ),
                          data: (settings) => _PublicationEditor(
                            key: ValueKey('$uid:$clinicId'),
                            uid: uid,
                            clinicId: clinicId,
                            slug: slug,
                            initial: settings,
                          ),
                        ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PublicationEditor extends ConsumerStatefulWidget {
  const _PublicationEditor({
    required this.uid,
    required this.clinicId,
    required this.slug,
    required this.initial,
    super.key,
  });
  final String uid, slug;
  final int clinicId;
  final DirectorySettings initial;
  @override
  ConsumerState<_PublicationEditor> createState() => _PublicationEditorState();
}

class _PublicationEditorState extends ConsumerState<_PublicationEditor> {
  final _form = GlobalKey<FormState>();
  late final Map<String, TextEditingController> _fields;
  late final List<TextEditingController> _extraPhones;
  late bool _published;
  bool _consent = false, _busy = false, _failed = false;
  String? _feedback;
  CancelToken? _request;
  bool get ar => ref.read(appLanguageProvider) == 'ar';
  String t(String en, String arabic) => ar ? arabic : en;
  @override
  void initState() {
    super.initState();
    _published = widget.initial.published;
    final profile = widget.initial.profile?.toJson() ?? <String, dynamic>{};
    _extraPhones = [
      for (final phone
          in widget.initial.profile?.additionalPublicPhones ?? <String>[])
        TextEditingController(text: phone),
    ];
    _fields = {
      for (final key in [
        'name',
        'nameAr',
        'specialty',
        'specialtyAr',
        'location',
        'locationAr',
        'description',
        'descriptionAr',
        'publicPhone',
        'publicEmail',
      ])
        key: TextEditingController(text: profile[key] as String? ?? ''),
    };
  }

  @override
  void dispose() {
    _request?.cancel();
    for (final field in _extraPhones) {
      field.dispose();
    }
    for (final field in _fields.values) {
      field.dispose();
    }
    super.dispose();
  }

  DirectoryProfile _profile() => DirectoryProfile.fromJson({
    'additionalPublicPhones': additionalClinicPhones(
      _fields['publicPhone']!.text,
      _extraPhones.map((field) => field.text),
    ),
    for (final entry in _fields.entries)
      entry.key: entry.key == 'publicPhone'
          ? publicPhoneDigits(entry.value.text)
          : entry.value.text.trim(),
  });
  Future<void> _save({bool publish = false, bool withdraw = false}) async {
    if (_busy) return;
    final finish = startNativeAction(
      ref,
      UsageEventScreenEnum.clinicPublication,
      withdraw
          ? UsageEventActionEnum.withdrawClinic
          : publish
          ? UsageEventActionEnum.publishClinic
          : UsageEventActionEnum.savePrivateProfile,
    );
    if ((!withdraw && !(_form.currentState?.validate() ?? false)) ||
        (publish && !_consent)) {
      finish(UsageEventOutcomeEnum.validation);
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    final input = DirectoryUpdate(
      published: publish,
      profile: withdraw ? null : _profile(),
      confirmPublic: publish ? true : null,
    );
    setState(() {
      _busy = true;
      _failed = false;
      _feedback = null;
    });
    final cancel = CancelToken();
    _request = cancel;
    try {
      final result =
          (await ref
                  .read(clinicApiProvider(widget.uid))
                  .getDirectoryApi()
                  .updateClinicDirectorySettings(
                    clinicId: widget.clinicId,
                    directoryUpdate: input,
                    cancelToken: cancel,
                  ))
              .data;
      if (result == null) throw const FormatException('missing_publication');
      finish(UsageEventOutcomeEnum.success);
      if (!mounted || cancel.isCancelled) return;
      setState(() {
        _published = result.published;
        _consent = false;
        if (!withdraw) {
          final profile = (result.profile ?? input.profile)!.toJson();
          for (final field in _fields.entries) {
            field.value.text = profile[field.key] as String;
          }
        }
        _feedback = withdraw
            ? 'withdrawn'
            : result.published
            ? 'public'
            : 'private';
      });
    } catch (error) {
      finish(nativeOutcome(error));
      if (mounted && !cancel.isCancelled) setState(() => _failed = true);
    } finally {
      if (mounted && !cancel.isCancelled) setState(() => _busy = false);
    }
  }

  Future<void> _withdraw() async {
    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          t('Withdraw this clinic listing?', 'هل تريد سحب إدراج العيادة؟'),
        ),
        content: Text(
          t(
            'People will no longer find this profile in the public directory. Your saved profile stays available privately.',
            'لن يظهر الملف في دليل العيادات العام. يبقى ملفك المحفوظ متاحًا بشكل خاص.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(t('Cancel', 'إلغاء')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(t('Confirm withdrawal', 'تأكيد السحب')),
          ),
        ],
      ),
    );
    if (accepted == true && mounted) await _save(withdraw: true);
  }

  Widget _field(
    String key,
    String label,
    int max, {
    bool required = false,
    bool area = false,
    TextInputType? keyboard,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: TextFormField(
      key: ValueKey('public-$key'),
      controller: _fields[key],
      enabled: !_busy,
      maxLength: max,
      minLines: area ? 3 : 1,
      maxLines: area ? 5 : 1,
      textDirection: key == 'publicEmail' || key == 'publicPhone'
          ? TextDirection.ltr
          : null,
      keyboardType:
          keyboard ?? (area ? TextInputType.multiline : TextInputType.text),
      textInputAction: area ? TextInputAction.newline : TextInputAction.done,
      onFieldSubmitted: (_) => FocusManager.instance.primaryFocus?.unfocus(),
      decoration: InputDecoration(labelText: label, counterText: ''),
      onChanged: (_) => setState(() {
        _consent = false;
        _feedback = null;
      }),
      validator: (value) {
        final text = value?.trim() ?? '';
        if (required && text.length < 2) {
          return t('Enter at least2 characters.', 'أدخل حرفين على الأقل.');
        }
        if (key == 'publicPhone' && !validPublicPhone(text)) {
          return t(
            'Use a valid public phone number.',
            'استخدم رقم هاتف عام صالحًا.',
          );
        }
        if (key == 'publicEmail' &&
            text.isNotEmpty &&
            !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(text)) {
          return t('Use a valid public email.', 'استخدم بريدًا عامًا صالحًا.');
        }
        return null;
      },
    ),
  );
  @override
  Widget build(BuildContext context) {
    ref.watch(appLanguageProvider);
    final profile = _profile(),
        name = directoryText(ar, profile.name, profile.nameAr);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 40),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            t('Public clinic profile', 'الملف العام للعيادة'),
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 12),
          Text(
            t(
              'Choose the clinic details you want everyone to see. Your workspace stays private.',
              'اختر تفاصيل العيادة التي تريد عرضها للجميع. تبقى مساحة عملك خاصة.',
            ),
          ),
          const SizedBox(height: 16),
          Text(
            _published
                ? t(
                    'Published in the clinic directory',
                    'منشورة في دليل العيادات',
                  )
                : t('Private — not listed', 'خاصة — غير مدرجة'),
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          if (_published)
            TextButton(
              onPressed: _busy
                  ? null
                  : () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            NativePublicClinicScreen(slug: widget.slug),
                      ),
                    ),
              child: Text(t('View published profile', 'عرض الملف المنشور')),
            ),
          if (_published)
            NativeClinicLinkPanel(
              slug: widget.slug,
              ar: ar,
              canCopy: () {
                final current = ref.read(authIdentityProvider).asData?.value;
                return _published &&
                    !_busy &&
                    current?.uid == widget.uid &&
                    current?.verified == true;
              },
              loadPublished: () async {
                final result = await ref
                    .read(publicDirectoryApiProvider)
                    .getPublicClinic(slug: widget.slug);
                if (result.data == null) {
                  throw const FormatException('missing_public_clinic');
                }
                return result.data!;
              },
            ),
          const SizedBox(height: 24),
          Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _field(
                  'name',
                  t('Public clinic name', 'اسم العيادة العام'),
                  100,
                  required: true,
                ),
                _field(
                  'specialty',
                  t('Specialty', 'التخصص'),
                  80,
                  required: true,
                ),
                _field(
                  'location',
                  t('City or area', 'المدينة أو المنطقة'),
                  160,
                  required: true,
                ),
                _field(
                  'description',
                  t('About the clinic (optional)', 'نبذة عن العيادة (اختياري)'),
                  1200,
                  area: true,
                ),
                _field(
                  'publicPhone',
                  t('Public phone (optional)', 'الهاتف العام (اختياري)'),
                  30,
                  keyboard: TextInputType.phone,
                ),
                for (var index = 0; index < _extraPhones.length; index++)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: TextFormField(
                          key: ValueKey(_extraPhones[index]),
                          controller: _extraPhones[index],
                          enabled: !_busy,
                          maxLength: 30,
                          keyboardType: TextInputType.phone,
                          textDirection: TextDirection.ltr,
                          decoration: InputDecoration(
                            labelText:
                                '${t('Additional public clinic phone', 'هاتف عام إضافي للعيادة')} ${MaterialLocalizations.of(context).formatDecimal(index + 1)}',
                          ),
                          onChanged: (_) => setState(() {
                            _consent = false;
                            _feedback = null;
                          }),
                          validator: (value) => validPublicPhone(value ?? '')
                              ? null
                              : t(
                                  'Use a valid public phone number.',
                                  'استخدم رقم هاتف عام صالحًا.',
                                ),
                        ),
                      ),
                      IconButton(
                        tooltip: t('Remove phone', 'حذف الهاتف'),
                        onPressed: _busy
                            ? null
                            : () {
                                final removed = _extraPhones[index];
                                setState(() {
                                  _extraPhones.removeAt(index);
                                  _consent = false;
                                  _feedback = null;
                                });
                                WidgetsBinding.instance.addPostFrameCallback(
                                  (_) => removed.dispose(),
                                );
                              },
                        icon: const Icon(Icons.remove_circle_outline),
                      ),
                    ],
                  ),
                OutlinedButton.icon(
                  key: const Key('public-add-phone'),
                  onPressed: _busy || _extraPhones.length >= 4
                      ? null
                      : () => setState(() {
                          _extraPhones.add(TextEditingController());
                          _consent = false;
                          _feedback = null;
                        }),
                  icon: const Icon(Icons.add),
                  label: Text(
                    t('Add another clinic number', 'إضافة رقم آخر للعيادة'),
                  ),
                ),
                Text(
                  t(
                    'One primary and up to four additional numbers. Patients see them when you publish.',
                    'رقم أساسي وأربعة أرقام إضافية كحد أقصى. تُعرض للمرضى عند النشر.',
                  ),
                ),
                _field(
                  'publicEmail',
                  t('Public email (optional)', 'البريد العام (اختياري)'),
                  254,
                  keyboard: TextInputType.emailAddress,
                ),
                ExpansionTile(
                  title: Text(
                    t(
                      'Arabic translations (optional)',
                      'ترجمة عربية (اختيارية)',
                    ),
                  ),
                  tilePadding: EdgeInsets.zero,
                  children: [
                    _field(
                      'nameAr',
                      t('Clinic name in Arabic', 'اسم العيادة بالعربية'),
                      100,
                    ),
                    _field(
                      'specialtyAr',
                      t('Specialty in Arabic', 'التخصص بالعربية'),
                      80,
                    ),
                    _field(
                      'locationAr',
                      t('Location in Arabic', 'الموقع بالعربية'),
                      160,
                    ),
                    _field(
                      'descriptionAr',
                      t(
                        'About the clinic in Arabic',
                        'نبذة عن العيادة بالعربية',
                      ),
                      1200,
                      area: true,
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          t('Preview', 'معاينة'),
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 12),
                        if (profile.name.isEmpty ||
                            profile.specialty.isEmpty ||
                            profile.location.isEmpty)
                          Text(
                            t(
                              'Complete the public name, specialty and location to preview your listing.',
                              'أكمل اسم العيادة والتخصص والموقع لمعاينة الإدراج.',
                            ),
                          )
                        else ...[
                          Text(
                            name,
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            directoryText(
                              ar,
                              profile.specialty,
                              profile.specialtyAr,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            directoryText(
                              ar,
                              profile.location,
                              profile.locationAr,
                            ),
                          ),
                          for (final phone in publishedClinicPhones(
                            profile.publicPhone,
                            profile.additionalPublicPhones,
                          ))
                            Text(phone, textDirection: TextDirection.ltr),
                          if (profile.publicEmail.isNotEmpty)
                            Text(
                              profile.publicEmail,
                              textDirection: TextDirection.ltr,
                            ),
                        ],
                      ],
                    ),
                  ),
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _consent,
                  onChanged: _busy
                      ? null
                      : (value) => setState(() => _consent = value ?? false),
                  title: Text(
                    t(
                      'I confirm these details may be shown publicly.',
                      'أوافق على عرض هذه التفاصيل للجميع.',
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: _busy || !_consent
                      ? null
                      : () => _save(publish: true),
                  child: Text(
                    _busy
                        ? t('Saving…', 'جارٍ الحفظ…')
                        : _published
                        ? t('Publish changes', 'نشر التغييرات')
                        : t('Publish profile', 'نشر الملف'),
                  ),
                ),
                if (!_published) ...[
                  const SizedBox(height: 12),
                  OutlinedButton(
                    onPressed: _busy ? null : _save,
                    child: Text(t('Save privately', 'حفظ بشكل خاص')),
                  ),
                ],
              ],
            ),
          ),
          if (_published)
            TextButton(
              onPressed: _busy ? null : _withdraw,
              child: Text(t('Withdraw listing', 'سحب الإدراج')),
            ),
          if (_failed || _feedback != null)
            Padding(
              padding: const EdgeInsets.only(top: 20),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  _failed
                      ? t(
                          'Your changes could not be confirmed. Please try again.',
                          'تعذر تأكيد التغييرات. حاول مرة أخرى.',
                        )
                      : switch (_feedback) {
                          'withdrawn' => t(
                            'Listing withdrawn. Your saved profile is private.',
                            'تم سحب الإدراج. ملفك المحفوظ خاص.',
                          ),
                          'public' => t(
                            'Public profile saved.',
                            'تم حفظ الملف العام.',
                          ),
                          _ => t(
                            'Profile saved privately.',
                            'تم حفظ الملف بشكل خاص.',
                          ),
                        },
                ),
              ),
            ),
        ],
      ),
    );
  }
}
