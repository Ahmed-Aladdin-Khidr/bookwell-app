import '../../guide/presentation/native_workspace_guide.dart';
import '../../appointments/presentation/native_appointments_screen.dart';
import '../../../core/analytics/native_usage_actions.dart';
import '../../invitations/presentation/native_invitation_panel.dart';
import '../../clinics/presentation/native_clinic_panel.dart';
import 'package:bookwell_sdk/bookwell_sdk.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/i18n/app_language.dart';
import '../../../core/network/api_providers.dart';
import '../data/account_provider.dart';

class NativeProfilePanel extends ConsumerWidget {
  const NativeProfilePanel({super.key, required this.uid});
  final String uid;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ar = ref.watch(appLanguageProvider) == 'ar';
    return ref
        .watch(accountProvider(uid))
        .when(
          loading: () => Padding(
            padding: const EdgeInsets.all(20),
            child: Semantics(
              liveRegion: true,
              child: Text(ar ? 'جارٍ تحميل ملفك…' : 'Loading your profile…'),
            ),
          ),
          error: (_, _) => Column(
            children: [
              Semantics(
                liveRegion: true,
                child: Text(
                  ar
                      ? 'تعذر تحميل ملفك. حاول مرة أخرى.'
                      : 'Your profile could not be loaded. Please try again.',
                ),
              ),
              OutlinedButton(
                onPressed: () => ref.invalidate(accountProvider(uid)),
                child: Text(ar ? 'حاول مرة أخرى' : 'Try again'),
              ),
            ],
          ),
          data: (account) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const NativeGuideReplay(),
              NativeGuideTarget(
                target: 'appointments',
                child: OutlinedButton.icon(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      settings: const RouteSettings(name: 'appointments'),
                      builder: (_) => const NativeAppointmentsScreen(),
                    ),
                  ),
                  icon: const Icon(Icons.event_available_outlined),
                  label: Text(ar ? 'مواعيدك' : 'Your appointments'),
                ),
              ),
              NativeInvitationPanel(key: ValueKey('invitation:$uid'), uid: uid),
              NativeClinicPanel(
                key: ValueKey('clinics:$uid'),
                uid: uid,
                accountId: account.user.id,
                clinics: account.clinics,
              ),
              NativeGuideTarget(
                target: 'account',
                child: NativeProfileForm(
                  key: ValueKey('$uid:${account.user.id}'),
                  uid: uid,
                  profile: account.user,
                ),
              ),
            ],
          ),
        );
  }
}

class NativeProfileForm extends ConsumerStatefulWidget {
  const NativeProfileForm({
    super.key,
    required this.uid,
    required this.profile,
  });
  final String uid;
  final User profile;
  @override
  ConsumerState<NativeProfileForm> createState() => _NativeProfileFormState();
}

class _NativeProfileFormState extends ConsumerState<NativeProfileForm> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name, _phone;
  late String _language;
  bool _busy = false;
  bool? _saved;
  CancelToken? _request;
  String text(String en, String ar) =>
      ref.read(appLanguageProvider) == 'ar' ? ar : en;
  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.profile.name);
    _phone = TextEditingController(text: widget.profile.phone);
    _language = widget.profile.language.name;
  }

  @override
  void dispose() {
    _request?.cancel();
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy) return;
    final finish = startNativeAction(
      ref,
      UsageEventScreenEnum.profile,
      UsageEventActionEnum.saveProfile,
    );
    if (!_form.currentState!.validate()) {
      finish(UsageEventOutcomeEnum.validation);
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _busy = true;
      _saved = null;
    });
    final request = CancelToken();
    _request = request;
    try {
      await ref
          .read(clinicApiProvider(widget.uid))
          .getAccountApi()
          .updateProfile(
            profileUpdate: ProfileUpdate(
              name: _name.text.trim(),
              phone: _phone.text.trim(),
              language: _language == 'ar'
                  ? ProfileUpdateLanguageEnum.ar
                  : ProfileUpdateLanguageEnum.en,
            ),
            cancelToken: request,
          );
      finish(UsageEventOutcomeEnum.success);
      if (mounted) setState(() => _saved = true);
    } catch (error) {
      finish(nativeOutcome(error));
      if (mounted) setState(() => _saved = false);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(appLanguageProvider);
    return Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 24),
          Semantics(
            header: true,
            child: Text(
              text('Your profile', 'ملفك الشخصي'),
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          const SizedBox(height: 12),
          Text(text('Sign-in email: ', 'بريد تسجيل الدخول: ')),
          SelectableText(
            widget.profile.email,
            textDirection: TextDirection.ltr,
          ),
          const SizedBox(height: 20),
          TextFormField(
            controller: _name,
            enabled: !_busy,
            autofillHints: const [AutofillHints.name],
            textCapitalization: TextCapitalization.words,
            maxLength: 100,
            decoration: InputDecoration(
              labelText: text('Full name', 'الاسم الكامل'),
            ),
            validator: (value) => (value?.trim().isEmpty ?? true)
                ? text('Enter your name.', 'أدخل اسمك.')
                : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _phone,
            enabled: !_busy,
            autofillHints: const [AutofillHints.telephoneNumber],
            textDirection: TextDirection.ltr,
            keyboardType: TextInputType.phone,
            maxLength: 30,
            decoration: InputDecoration(
              labelText: text('Phone (optional)', 'الهاتف (اختياري)'),
            ),
            validator: (value) =>
                RegExp(r'^[0-9+() .-]*$').hasMatch(value?.trim() ?? '')
                ? null
                : text('Enter a valid phone number.', 'أدخل رقم هاتف صحيحًا.'),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _language,
            isExpanded: true,
            decoration: InputDecoration(
              labelText: text('Preferred language', 'اللغة المفضلة'),
            ),
            items: const [
              DropdownMenuItem(value: 'en', child: Text('English')),
              DropdownMenuItem(value: 'ar', child: Text('العربية')),
            ],
            onChanged: _busy
                ? null
                : (value) => setState(() => _language = value ?? 'en'),
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _busy ? null : _save,
            child: Text(
              _busy
                  ? text('Please wait…', 'يرجى الانتظار…')
                  : text('Save profile', 'حفظ الملف'),
            ),
          ),
          if (_saved != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  _saved!
                      ? text('Profile saved.', 'تم حفظ الملف.')
                      : text(
                          'Your changes could not be saved. Please try again.',
                          'تعذر حفظ التغييرات. حاول مرة أخرى.',
                        ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
