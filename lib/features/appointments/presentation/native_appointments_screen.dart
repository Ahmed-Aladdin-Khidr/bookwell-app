import '../../directory/presentation/clinic_phone_links.dart';
import '../../video/presentation/native_video_screen.dart';
import '../../notifications/presentation/native_notification_action.dart';
import '../../queue/presentation/native_queue_screen.dart';
import '../data/action_outcome.dart';
import '../data/clinic_arrival.dart';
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
import '../data/appointment_providers.dart';
import 'appointment_status.dart';

class NativeAppointmentsScreen extends ConsumerWidget {
  const NativeAppointmentsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final identity = ref.watch(authIdentityProvider),
        ar = ref.watch(appLanguageProvider) == 'ar',
        user = identity.asData?.value;
    if (!identity.isLoading && user?.verified != true) {
      return const NativeAuthScreen();
    }
    final provider = user?.verified == true
        ? myAppointmentsProvider(user!.uid)
        : null;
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
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: provider == null || identity.isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : ref
                        .watch(provider)
                        .when(
                          skipLoadingOnRefresh: false,
                          loading: () =>
                              const Center(child: CircularProgressIndicator()),
                          error: (_, _) => ListView(
                            padding: const EdgeInsets.all(24),
                            children: [
                              Text(
                                ar
                                    ? 'تعذر تحميل المواعيد. حاول مرة أخرى.'
                                    : 'Appointments could not be loaded. Try again.',
                              ),
                              OutlinedButton(
                                onPressed: () => ref.invalidate(provider),
                                child: Text(ar ? 'حاول مرة أخرى' : 'Try again'),
                              ),
                            ],
                          ),
                          data: (page) => NativeAppointmentList(
                            key: ValueKey(user!.uid),
                            uid: user.uid,
                            initial: page,
                          ),
                        ),
            ),
          ),
        ),
      ),
    );
  }
}

class NativeAppointmentList extends ConsumerStatefulWidget {
  const NativeAppointmentList({
    required this.uid,
    required this.initial,
    super.key,
  });
  final String uid;
  final PatientAppointmentPage initial;
  @override
  ConsumerState<NativeAppointmentList> createState() =>
      _NativeAppointmentListState();
}

class _NativeAppointmentListState extends ConsumerState<NativeAppointmentList> {
  late final List<PatientAppointment> _items = List.of(
    widget.initial.appointments,
  );
  late String? _next = widget.initial.nextAfter;
  bool _busy = false, _failed = false, _confirming = false;
  String? _notice;
  CancelToken? _request;
  String t(String en, String ar) =>
      ref.read(appLanguageProvider) == 'ar' ? ar : en;
  @override
  void dispose() {
    _request?.cancel();
    super.dispose();
  }

  Future<void> _more() async {
    if (_busy || _next == null) return;
    setState(() {
      _busy = true;
      _failed = false;
    });
    final cancel = CancelToken();
    _request = cancel;
    final finish = startNativeLoad(ref, UsageEventScreenEnum.appointment);
    try {
      final page =
          (await ref
                  .read(clinicApiProvider(widget.uid))
                  .getAppointmentsApi()
                  .listMyAppointments(
                    after: _next,
                    limit: 20,
                    cancelToken: cancel,
                  ))
              .data;
      if (page == null) throw const FormatException('missing_appointments');
      if (mounted && !cancel.isCancelled) {
        setState(() {
          _items.addAll(
            page.appointments.where(
              (item) => !_items.any((old) => old.id == item.id),
            ),
          );
          _next = page.nextAfter;
        });
      }
      finish(
        cancel.isCancelled
            ? UsageEventOutcomeEnum.cancelled
            : UsageEventOutcomeEnum.success,
      );
    } catch (error) {
      finish(
        cancel.isCancelled
            ? UsageEventOutcomeEnum.cancelled
            : nativeOutcome(error),
      );
      if (mounted && !cancel.isCancelled) setState(() => _failed = true);
    } finally {
      if (mounted && !cancel.isCancelled) setState(() => _busy = false);
    }
  }

  Future<void> _arrive(PatientAppointment item) async {
    if (_busy || _confirming) return;
    _confirming = true;
    try {
      final approved = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(
            t("Tell reception you are here?", 'إبلاغ الاستقبال بوصولك؟'),
          ),
          content: Text(
            t(
              'Reception will verify your presence before check-in.',
              'سيتحقق الاستقبال من حضورك قبل تسجيل الوصول.',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(t('Not yet', 'ليس الآن')),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(t('Send arrival request', 'إرسال طلب الوصول')),
            ),
          ],
        ),
      );
      if (approved != true || !mounted) return;
      setState(() {
        _busy = true;
        _notice = null;
      });
      final finish = startNativeAction(
        ref,
        UsageEventScreenEnum.appointment,
        UsageEventActionEnum.requestArrival,
      );
      final cancel = CancelToken();
      _request = cancel;
      try {
        final updated =
            (await ref
                    .read(clinicApiProvider(widget.uid))
                    .getAppointmentsApi()
                    .requestAppointmentArrival(
                      appointmentId: item.id,
                      arrivalRequest: ArrivalRequest(confirmPresent: true),
                      cancelToken: cancel,
                    ))
                .data;
        if (updated == null) throw const FormatException('missing_appointment');
        if (mounted && !cancel.isCancelled) {
          setState(() {
            final index = _items.indexWhere((old) => old.id == item.id);
            if (index >= 0) _items[index] = updated;
            _notice =
                updated.status == PatientAppointmentStatusEnum.scheduled &&
                    updated.arrivalRequestedAt != null
                ? 'arrival'
                : updated.status == PatientAppointmentStatusEnum.checkedIn &&
                      updated.checkedInAt != null
                ? 'checkedIn'
                : 'changed';
          });
        }
        finish(
          cancel.isCancelled
              ? UsageEventOutcomeEnum.cancelled
              : appointmentActionOutcome(AppointmentAction.arrive, updated),
        );
      } catch (error) {
        finish(
          cancel.isCancelled
              ? UsageEventOutcomeEnum.cancelled
              : nativeOutcome(error),
        );
        if (mounted && !cancel.isCancelled) setState(() => _notice = 'failed');
      }
    } finally {
      _confirming = false;
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _cancel(PatientAppointment item) async {
    if (_busy || _confirming) return;
    _confirming = true;
    try {
      final approved = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(t('Cancel appointment?', 'إلغاء الموعد؟')),
          content: Text(
            t(
              'The time may become available to someone else.',
              'قد يصبح الوقت متاحًا لشخص آخر.',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(t('Keep appointment', 'الاحتفاظ بالموعد')),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(t('Yes, cancel appointment', 'نعم، ألغِ الموعد')),
            ),
          ],
        ),
      );
      if (approved != true || !mounted) return;
      setState(() => _busy = true);
      final finish = startNativeAction(
            ref,
            UsageEventScreenEnum.appointment,
            UsageEventActionEnum.cancelAppointment,
          ),
          cancel = CancelToken();
      _request = cancel;
      setState(() => _notice = null);
      try {
        final updated =
            (await ref
                    .read(clinicApiProvider(widget.uid))
                    .getAppointmentsApi()
                    .cancelMyAppointment(
                      appointmentId: item.id,
                      cancelToken: cancel,
                    ))
                .data;
        if (updated == null) throw const FormatException('missing_appointment');
        if (mounted && !cancel.isCancelled) {
          setState(() {
            final index = _items.indexWhere((old) => old.id == item.id);
            if (index >= 0) _items[index] = updated;
            _notice = updated.status == PatientAppointmentStatusEnum.cancelled
                ? 'cancelled'
                : 'changed';
          });
        }
        finish(
          cancel.isCancelled
              ? UsageEventOutcomeEnum.cancelled
              : appointmentActionOutcome(AppointmentAction.cancel, updated),
        );
      } catch (error) {
        finish(
          cancel.isCancelled
              ? UsageEventOutcomeEnum.cancelled
              : nativeOutcome(error),
        );
        if (mounted && !cancel.isCancelled) setState(() => _notice = 'failed');
      }
    } finally {
      _confirming = false;
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ar = ref.watch(appLanguageProvider) == 'ar';
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
      children: [
        Semantics(
          header: true,
          child: Text(
            t('Your appointments', 'مواعيدك'),
            style: Theme.of(context).textTheme.headlineSmall,
          ),
        ),
        const SizedBox(height: 16),
        if (_busy) const LinearProgressIndicator(),
        if (_notice != null)
          Semantics(
            liveRegion: true,
            child: Text(switch (_notice) {
              'cancelled' => t('Appointment cancelled.', 'تم إلغاء الموعد.'),
              'arrival' => t(
                'Arrival sent to reception. Please wait for reception to confirm check-in.',
                'تم إبلاغ الاستقبال بوصولك. انتظر تأكيد تسجيل الوصول من الاستقبال.',
              ),
              'checkedIn' => t(
                'Reception has already confirmed your arrival.',
                'أكد الاستقبال وصولك بالفعل.',
              ),
              'changed' => t(
                'Your appointment has changed. Review its current status or contact the clinic.',
                'تغيّر موعدك. راجع حالته الحالية أو تواصل مع العيادة.',
              ),
              _ => t(
                'We could not confirm the change. Your appointment is kept. Try again.',
                'تعذر تأكيد التغيير. احتفظنا بموعدك. حاول مرة أخرى.',
              ),
            }),
          ),
        if (_failed) ...[
          Text(
            t(
              'More appointments could not be loaded. Try again.',
              'تعذر تحميل المزيد من المواعيد. حاول مرة أخرى.',
            ),
          ),
          OutlinedButton(
            onPressed: _busy ? null : _more,
            child: Text(t('Try again', 'حاول مرة أخرى')),
          ),
        ],
        if (_items.isEmpty)
          Text(
            t(
              'No appointments yet. Browse clinics and choose an available time.',
              'لا توجد مواعيد بعد. تصفح العيادات واختر وقتًا متاحًا.',
            ),
          ),
        for (final item in _items)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  ar && item.clinic.nameAr.isNotEmpty
                      ? item.clinic.nameAr
                      : item.clinic.name,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                Text(appointmentStatus(item.status, ar)),
                if (item.kind == PatientAppointmentKindEnum.clinic &&
                    [
                      PatientAppointmentStatusEnum.scheduled,
                      PatientAppointmentStatusEnum.checkedIn,
                      PatientAppointmentStatusEnum.inConsultation,
                    ].contains(item.status))
                  OutlinedButton(
                    onPressed: () async {
                      await Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          settings: const RouteSettings(name: 'patient_queue'),
                          builder: (_) => NativePatientQueueScreen(
                            uid: widget.uid,
                            appointment: item,
                          ),
                        ),
                      );
                      if (mounted) {
                        ref.invalidate(myAppointmentsProvider(widget.uid));
                      }
                    },
                    child: Text(
                      t('View clinic queue', 'عرض قائمة انتظار العيادة'),
                    ),
                  ),
                if (item.kind == PatientAppointmentKindEnum.video &&
                    [
                      PatientAppointmentStatusEnum.scheduled,
                      PatientAppointmentStatusEnum.inConsultation,
                    ].contains(item.status))
                  OutlinedButton.icon(
                    icon: const Icon(Icons.video_call_outlined),
                    label: Text(t('Open consultation', 'افتح الاستشارة')),
                    onPressed: () async {
                      await Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          settings: const RouteSettings(name: 'video'),
                          builder: (_) => NativeVideoScreen(
                            uid: widget.uid,
                            appointmentId: item.id,
                          ),
                        ),
                      );
                      if (mounted) {
                        ref.invalidate(myAppointmentsProvider(widget.uid));
                      }
                    },
                  ),
                NativeSlotCard(
                  slot: PublicSlot(
                    id: item.slotId,
                    publicName: item.practitioner.publicName,
                    publicNameAr: item.practitioner.publicNameAr,
                    startsAt: item.startsAt,
                    endsAt: item.endsAt,
                    kind: item.kind == PatientAppointmentKindEnum.clinic
                        ? PublicSlotKindEnum.clinic
                        : PublicSlotKindEnum.video,
                  ),
                  zone: item.clinic.timezone,
                  arabic: ar,
                ),
                Text(
                  ar && item.clinic.locationAr.isNotEmpty
                      ? item.clinic.locationAr
                      : item.clinic.location,
                ),
                ClinicPhoneLinks(
                  primary: item.clinic.publicPhone,
                  additional: item.clinic.additionalPublicPhones,
                  ar: ar,
                ),
                if (item.clinic.publicEmail.isNotEmpty)
                  SelectableText(
                    [
                      item.clinic.publicEmail,
                    ].where((value) => value.isNotEmpty).join(' · '),
                    textDirection: TextDirection.ltr,
                  ),
                if (!item.practitionerAvailable &&
                    [
                      PatientAppointmentStatusEnum.scheduled,
                      PatientAppointmentStatusEnum.checkedIn,
                    ].contains(item.status))
                  Text(
                    t(
                      'This clinician is no longer assigned. Contact the clinic to confirm your appointment.',
                      'لم يعد هذا الممارس مُعيّنًا للموعد. تواصل مع العيادة لتأكيد موعدك.',
                    ),
                  ),
                if (item.status == PatientAppointmentStatusEnum.scheduled &&
                    item.arrivalRequestedAt != null)
                  Text(
                    t(
                      'Waiting for reception to confirm your arrival.',
                      'في انتظار تأكيد الاستقبال لوصولك.',
                    ),
                  ),
                if (canRequestClinicArrival(item))
                  FilledButton(
                    onPressed: _busy ? null : () => _arrive(item),
                    child: Text(t("I'm at the clinic", 'أنا في العيادة')),
                  ),
                if ([
                  PatientAppointmentStatusEnum.scheduled,
                  PatientAppointmentStatusEnum.checkedIn,
                ].contains(item.status))
                  OutlinedButton(
                    onPressed: _busy ? null : () => _cancel(item),
                    child: Text(t('Cancel appointment', 'إلغاء الموعد')),
                  ),
              ],
            ),
          ),
        if (_next != null && !_failed)
          OutlinedButton(
            onPressed: _busy ? null : _more,
            child: Text(t('Show more appointments', 'عرض المزيد من المواعيد')),
          ),
        TextButton(
          onPressed: _busy
              ? null
              : () => ref.invalidate(myAppointmentsProvider(widget.uid)),
          child: Text(t('Refresh appointments', 'تحديث المواعيد')),
        ),
      ],
    );
  }
}
