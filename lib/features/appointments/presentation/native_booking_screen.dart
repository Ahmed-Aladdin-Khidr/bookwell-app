import '../../directory/presentation/clinic_phone_links.dart';
import '../../patient_contact/domain/patient_contact.dart';
import '../data/action_outcome.dart';
import 'appointment_status.dart';
import 'dart:convert';
import 'dart:math';
import 'package:bookwell_sdk/bookwell_sdk.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/analytics/native_usage_actions.dart';
import '../../../core/analytics/usage_preferences_sheet.dart';
import '../../../core/branding/bookwell_brand.dart';
import '../../../core/i18n/app_language.dart';
import '../../../core/network/api_providers.dart';
import '../../auth/data/auth_providers.dart';
import '../../auth/presentation/native_auth_screen.dart';
import '../../availability/presentation/slot_card.dart';
import '../../profile/data/account_provider.dart';
import '../data/appointment_providers.dart';
import 'native_appointments_screen.dart';

class NativeBookingScreen extends ConsumerWidget {
  const NativeBookingScreen({
    required this.slug,
    required this.slotId,
    this.contact,
    this.contactOwnerUid,
    super.key,
  });
  final String slug, slotId;
  final PatientContactDraft? contact;
  final String? contactOwnerUid;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final identity = ref.watch(authIdentityProvider),
        ar = ref.watch(appLanguageProvider) == 'ar';
    final user = identity.asData?.value;
    if (!identity.isLoading && user?.verified != true) {
      return const NativeAuthScreen();
    }
    final account = user?.verified == true
        ? ref.watch(accountProvider(user!.uid))
        : null;
    final preview = user?.verified == true
        ? ref.watch(bookingPreviewProvider(slug, slotId))
        : null;
    final loading =
        identity.isLoading ||
        account?.isLoading == true ||
        preview?.isLoading == true;
    final failed = account?.hasError == true || preview?.hasError == true;
    final gone =
        preview?.error is DioException &&
        (preview!.error as DioException).response?.statusCode == 404;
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
              constraints: const BoxConstraints(maxWidth: 760),
              child: loading
                  ? const Center(child: CircularProgressIndicator())
                  : failed
                  ? ListView(
                      padding: const EdgeInsets.all(24),
                      children: [
                        Text(
                          gone
                              ? (ar
                                    ? 'هذا الموعد لم يعد متاحًا. اختر وقتًا آخر.'
                                    : 'This time is no longer available. Choose another time.')
                              : (ar
                                    ? 'تعذر تحميل تفاصيل الموعد. حاول مرة أخرى.'
                                    : 'Appointment details could not be loaded. Try again.'),
                        ),
                        OutlinedButton(
                          onPressed: () {
                            if (user != null) {
                              ref.invalidate(accountProvider(user.uid));
                            }
                            ref.invalidate(
                              bookingPreviewProvider(slug, slotId),
                            );
                          },
                          child: Text(ar ? 'حاول مرة أخرى' : 'Try again'),
                        ),
                      ],
                    )
                  : account?.asData?.value != null &&
                        preview?.asData?.value != null
                  ? NativeBookingForm(
                      key: ValueKey('${user!.uid}:$slug:$slotId'),
                      uid: user.uid,
                      contact: contactOwnerUid == user.uid ? contact : null,
                      profile: account!.asData!.value.user,
                      preview: preview!.asData!.value,
                    )
                  : const SizedBox.shrink(),
            ),
          ),
        ),
      ),
    );
  }
}

class NativeBookingForm extends ConsumerStatefulWidget {
  const NativeBookingForm({
    required this.uid,
    required this.profile,
    required this.preview,
    this.contact,
    super.key,
  });
  final String uid;
  final PatientContactDraft? contact;
  final User profile;
  final BookingPreview preview;
  @override
  ConsumerState<NativeBookingForm> createState() => _NativeBookingFormState();
}

class _NativeBookingFormState extends ConsumerState<NativeBookingForm> {
  late final TextEditingController _name = TextEditingController(
        text: widget.contact?.name ?? widget.profile.name,
      ),
      _phone = TextEditingController(
        text: widget.contact?.phone ?? widget.profile.phone,
      );
  late User _profile = widget.profile;
  late final String _requestId = base64UrlEncode(
    List.generate(24, (_) => Random.secure().nextInt(256)),
  );
  bool _consent = false, _busy = false;
  String? _failure;
  PatientAppointment? _result;
  CancelToken? _request;
  String t(String en, String ar) =>
      ref.read(appLanguageProvider) == 'ar' ? ar : en;
  @override
  void dispose() {
    _request?.cancel();
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _book() async {
    if (_busy) return;
    final finish = startNativeAction(
      ref,
      UsageEventScreenEnum.booking,
      UsageEventActionEnum.bookAppointment,
    );
    final checked = patientContact(name: _name.text, phone: _phone.text);
    if (!_consent || checked.contact == null) {
      setState(() => _failure = 'validation');
      finish(UsageEventOutcomeEnum.validation);
      return;
    }
    final contact = checked.contact!;
    _name.text = contact.name;
    _phone.text = contact.phone;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _busy = true;
      _failure = null;
    });
    final cancel = CancelToken();
    _request = cancel;
    try {
      final client = ref.read(clinicApiProvider(widget.uid));
      if (_name.text.trim() != _profile.name ||
          _phone.text.trim() != _profile.phone) {
        final saved = (await client.getAccountApi().updateProfile(
          profileUpdate: ProfileUpdate(
            name: _name.text.trim(),
            phone: _phone.text.trim(),
            language: ref.read(appLanguageProvider) == 'ar'
                ? ProfileUpdateLanguageEnum.ar
                : ProfileUpdateLanguageEnum.en,
          ),
          cancelToken: cancel,
        )).data;
        if (saved == null) throw const FormatException('missing_profile');
        if (!mounted || cancel.isCancelled) {
          finish(UsageEventOutcomeEnum.cancelled);
          return;
        }
        _profile = saved;
      }
      final result = (await client.getAppointmentsApi().bookAppointment(
        appointmentCreate: AppointmentCreate(
          slotId: widget.preview.slot.id,
          confirmClinicAccess: true,
          patientName: contact.name,
          patientPhone: contact.phone,
          requestId: _requestId,
        ),
        cancelToken: cancel,
      )).data;
      if (result == null) throw const FormatException('missing_appointment');
      if (!mounted || cancel.isCancelled) {
        finish(UsageEventOutcomeEnum.cancelled);
        return;
      }
      setState(() => _result = result);
      ref.invalidate(myAppointmentsProvider(widget.uid));
      finish(appointmentActionOutcome(AppointmentAction.book, result));
    } catch (error) {
      finish(
        cancel.isCancelled
            ? UsageEventOutcomeEnum.cancelled
            : nativeOutcome(error),
      );
      if (mounted && !cancel.isCancelled) {
        setState(
          () =>
              _failure = nativeOutcome(error) == UsageEventOutcomeEnum.conflict
              ? 'conflict'
              : 'failed',
        );
      }
    } finally {
      if (mounted && !cancel.isCancelled) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ar = ref.watch(appLanguageProvider) == 'ar',
        p = widget.preview.clinic.profile,
        result = _result;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
      children: [
        Semantics(
          header: true,
          child: Text(
            result == null
                ? t('Review your appointment', 'راجع موعدك')
                : result.status == PatientAppointmentStatusEnum.scheduled
                ? t('Appointment booked', 'تم حجز الموعد')
                : appointmentStatus(result.status, ar),
            style: Theme.of(context).textTheme.headlineSmall,
          ),
        ),
        const SizedBox(height: 16),
        if (result == null) ...[
          Text(
            ar && p.nameAr.isNotEmpty ? p.nameAr : p.name,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          Text(ar && p.locationAr.isNotEmpty ? p.locationAr : p.location),
          ClinicPhoneLinks(
            primary: p.publicPhone,
            additional: p.additionalPublicPhones,
            ar: ar,
          ),
          NativeSlotCard(
            slot: widget.preview.slot,
            zone: widget.preview.clinic.timezone,
            arabic: ar,
          ),
          const SizedBox(height: 16),
          Text(
            t(
              'These details will be saved in your profile and shared with this clinic after you confirm.',
              'ستُحفظ هذه البيانات في ملفك وتُشارك مع العيادة بعد التأكيد.',
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            key: const ValueKey("booking-name"),
            controller: _name,
            enabled: !_busy,
            autofillHints: const [AutofillHints.name],
            maxLength: 100,
            decoration: InputDecoration(
              labelText: t('Full name', 'الاسم الكامل'),
            ),
            onChanged: (_) => setState(() {
              _consent = false;
              _failure = null;
            }),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey("booking-phone"),
            controller: _phone,
            enabled: !_busy,
            autofillHints: const [AutofillHints.telephoneNumber],
            keyboardType: TextInputType.phone,
            textDirection: TextDirection.ltr,
            maxLength: 30,
            decoration: InputDecoration(
              labelText: t(
                'Phone with country code (required)',
                'الهاتف برمز الدولة (مطلوب)',
              ),
            ),
            onChanged: (_) => setState(() {
              _consent = false;
              _failure = null;
            }),
          ),
          Text(t('Sign-in email', 'بريد تسجيل الدخول')),
          SelectableText(_profile.email, textDirection: TextDirection.ltr),
          const SizedBox(height: 12),
          CheckboxListTile(
            key: const ValueKey("booking-consent"),
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: _consent,
            onChanged: _busy
                ? null
                : (value) => setState(() => _consent = value == true),
            title: Text(
              t(
                'I agree to share my reviewed name, sign-in email and phone number with this clinic to manage my appointment.',
                'أوافق على مشاركة اسمي وبريد تسجيل الدخول ورقم هاتفي مع هذه العيادة لإدارة موعدي.',
              ),
            ),
          ),
          if (_failure != null)
            Semantics(
              liveRegion: true,
              child: Text(switch (_failure) {
                'validation' => t(
                  'Add your name, check your phone and approve sharing your contact details.',
                  'أضف اسمك وتحقق من الهاتف ووافق على مشاركة بيانات التواصل.',
                ),
                'conflict' => t(
                  'This time conflicts with a booking or is no longer available. Choose another time.',
                  'يتعارض الوقت مع حجز قائم أو لم يعد متاحًا. اختر وقتًا آخر.',
                ),
                _ => t(
                  'We could not confirm the change. Your details are kept. Try again to check the same request.',
                  'تعذر تأكيد التغيير. احتفظنا ببياناتك. أعد المحاولة للتحقق من الطلب نفسه.',
                ),
              }),
            ),
          const SizedBox(height: 16),
          FilledButton(
            key: const ValueKey("booking-submit"),
            onPressed: _busy ? null : _book,
            child: Text(
              _busy
                  ? t('Saving…', 'جارٍ الحفظ…')
                  : t('Confirm appointment', 'تأكيد الموعد'),
            ),
          ),
        ] else ...[
          ClinicPhoneLinks(
            primary: result.clinic.publicPhone,
            additional: result.clinic.additionalPublicPhones,
            ar: ar,
          ),
          Semantics(
            liveRegion: true,
            child: Text(
              result.status == PatientAppointmentStatusEnum.cancelled
                  ? t(
                      'This booking was already cancelled. Choose a new time to book again.',
                      'تم إلغاء هذا الحجز سابقًا. اختر وقتًا جديدًا للحجز مرة أخرى.',
                    )
                  : result.status == PatientAppointmentStatusEnum.scheduled
                  ? t(
                      'Your time is reserved. Reception will confirm your arrival at the clinic.',
                      'وقتك محجوز. سيؤكد الاستقبال وصولك عند حضورك للعيادة.',
                    )
                  : appointmentStatus(result.status, ar),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            ar && result.clinic.nameAr.isNotEmpty
                ? result.clinic.nameAr
                : result.clinic.name,
          ),
          NativeSlotCard(
            slot: PublicSlot(
              id: result.slotId,
              publicName: result.practitioner.publicName,
              publicNameAr: result.practitioner.publicNameAr,
              startsAt: result.startsAt,
              endsAt: result.endsAt,
              kind: result.kind == PatientAppointmentKindEnum.clinic
                  ? PublicSlotKindEnum.clinic
                  : PublicSlotKindEnum.video,
            ),
            zone: result.clinic.timezone,
            arabic: ar,
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pushReplacement(
              MaterialPageRoute<void>(
                settings: const RouteSettings(name: 'appointments'),
                builder: (_) => const NativeAppointmentsScreen(),
              ),
            ),
            child: Text(t('Your appointments', 'مواعيدك')),
          ),
        ],
      ],
    );
  }
}
