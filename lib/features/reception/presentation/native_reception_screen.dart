import '../../patient_contact/domain/patient_contact.dart';
import '../../video/presentation/native_video_screen.dart';
import '../../notifications/presentation/native_notification_action.dart';
import '../../appointments/data/action_outcome.dart';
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
import '../../availability/data/clinic_time.dart';
import '../../availability/presentation/slot_card.dart';
import '../../appointments/presentation/appointment_status.dart';
import '../data/clinic_day.dart';
import '../data/reception_providers.dart';

class NativeReceptionScreen extends ConsumerStatefulWidget {
  const NativeReceptionScreen({
    required this.uid,
    required this.clinic,
    this.initialDay,
    super.key,
  });
  final String uid;
  final String? initialDay;
  final ClinicMembership clinic;
  @override
  ConsumerState<NativeReceptionScreen> createState() =>
      _NativeReceptionScreenState();
}

class _NativeReceptionScreenState extends ConsumerState<NativeReceptionScreen> {
  late String _day =
      widget.initialDay ?? currentClinicDay(widget.clinic.timezone);
  String t(String en, String ar) =>
      ref.read(appLanguageProvider) == 'ar' ? ar : en;
  Future<void> _chooseDay() async {
    final date = DateTime.parse(_day),
        picked = await showDatePicker(
          context: context,
          initialDate: date,
          currentDate: DateTime.parse(currentClinicDay(widget.clinic.timezone)),
          firstDate: DateTime(1970, 1, 2),
          lastDate: DateTime(2100, 12, 31),
        );
    if (mounted && picked != null) {
      setState(() => _day = clinicCalendarDate(picked));
    }
  }

  @override
  Widget build(BuildContext context) {
    final ar = ref.watch(appLanguageProvider) == 'ar',
        identityState = ref.watch(authIdentityProvider),
        identity = identityState.asData?.value,
        clinic = widget.clinic;
    final allowed =
        identity?.uid == widget.uid &&
        identity?.verified == true &&
        (clinic.isOwner || clinic.role != ClinicMembershipRoleEnum.patient);
    final scope = '${clinic.role.name}:${clinic.isOwner}',
        provider = clinicAppointmentsProvider(
          widget.uid,
          clinic.clinicId,
          _day,
          clinic.timezone,
          scope,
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
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: identityState.isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : !allowed
                  ? Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        t(
                          'Sign in again or check your clinic access.',
                          'سجّل الدخول مجددًا أو تحقق من وصولك للعيادة.',
                        ),
                      ),
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Semantics(
                                header: true,
                                child: Text(
                                  t('Clinic appointments', 'مواعيد العيادة'),
                                  style: Theme.of(
                                    context,
                                  ).textTheme.headlineSmall,
                                ),
                              ),
                              const SizedBox(height: 12),
                              OutlinedButton.icon(
                                key: const ValueKey('reception-day'),
                                onPressed: _chooseDay,
                                icon: const Icon(Icons.calendar_month_outlined),
                                label: Text(
                                  MaterialLocalizations.of(
                                    context,
                                  ).formatMediumDate(DateTime.parse(_day)),
                                ),
                              ),
                              Text(
                                clinic.timezone,
                                textDirection: TextDirection.ltr,
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: ref
                              .watch(provider)
                              .when(
                                skipLoadingOnRefresh: false,
                                loading: () => const Center(
                                  child: CircularProgressIndicator(),
                                ),
                                error: (_, _) => ListView(
                                  padding: const EdgeInsets.all(24),
                                  children: [
                                    Text(
                                      t(
                                        'Appointments could not be loaded. Check your clinic access or try again.',
                                        'تعذر تحميل المواعيد. تحقق من وصولك للعيادة أو حاول مجددًا.',
                                      ),
                                    ),
                                    OutlinedButton(
                                      onPressed: () => ref.invalidate(provider),
                                      child: Text(
                                        t('Try again', 'حاول مرة أخرى'),
                                      ),
                                    ),
                                  ],
                                ),
                                data: (page) => NativeReceptionList(
                                  key: ValueKey(
                                    '${widget.uid}:${clinic.clinicId}:$scope:$_day:${clinic.timezone}',
                                  ),
                                  uid: widget.uid,
                                  clinic: clinic,
                                  day: _day,
                                  initial: page,
                                  onRefresh: () => ref.invalidate(provider),
                                ),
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

class NativeReceptionList extends ConsumerStatefulWidget {
  const NativeReceptionList({
    required this.uid,
    required this.clinic,
    required this.day,
    required this.initial,
    required this.onRefresh,
    super.key,
  });
  final String uid, day;
  final ClinicMembership clinic;
  final StaffAppointmentPage initial;
  final VoidCallback onRefresh;
  @override
  ConsumerState<NativeReceptionList> createState() =>
      _NativeReceptionListState();
}

class _NativeReceptionListState extends ConsumerState<NativeReceptionList> {
  late final List<StaffAppointment> _rows = List.of(
    widget.initial.appointments,
  );
  late String? _next = widget.initial.nextAfter;
  bool _busy = false, _confirming = false, _failed = false, _denied = false;
  String? _notice;
  CancelToken? _request;
  String t(String en, String ar) =>
      ref.read(appLanguageProvider) == 'ar' ? ar : en;
  @override
  void dispose() {
    _request?.cancel();
    super.dispose();
  }

  bool eligible(StaffAppointment row) {
    final item = row.appointment;
    if (item.kind != PatientAppointmentKindEnum.clinic ||
        item.status != PatientAppointmentStatusEnum.scheduled ||
        !item.practitionerAvailable) {
      return false;
    }
    try {
      return currentClinicDay(item.clinic.timezone) ==
          clinicCalendarDate(
            clinicInstant(item.startsAt, item.clinic.timezone),
          );
    } catch (_) {
      return false;
    }
  }

  void _loseAccess() {
    _rows.clear();
    _next = null;
    _denied = true;
  }

  Future<void> _more() async {
    if (_busy || _next == null) return;
    setState(() {
      _busy = true;
      _failed = false;
    });
    final cancel = CancelToken();
    _request = cancel;
    final finish = startNativeLoad(ref, UsageEventScreenEnum.clinic);
    try {
      final range = clinicDayWindow(widget.day, widget.clinic.timezone),
          page =
              (await ref
                      .read(clinicApiProvider(widget.uid))
                      .getReceptionApi()
                      .getClinicAppointments(
                        clinicId: widget.clinic.clinicId,
                        from: range.from,
                        until: range.until,
                        after: _next,
                        limit: 20,
                        cancelToken: cancel,
                      ))
                  .data;
      if (page == null) {
        throw const FormatException('missing_clinic_appointments');
      }
      if (mounted && !cancel.isCancelled) {
        setState(() {
          _rows.addAll(
            page.appointments.where(
              (row) =>
                  !_rows.any((old) => old.appointment.id == row.appointment.id),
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
      if (mounted && !cancel.isCancelled) {
        setState(() {
          _failed = true;
          if (nativeOutcome(error) == UsageEventOutcomeEnum.permission) {
            _loseAccess();
          }
        });
      }
    } finally {
      if (mounted && !cancel.isCancelled) setState(() => _busy = false);
    }
  }

  Future<void> _checkIn(StaffAppointment row) async {
    if (_busy || _confirming) return;
    _confirming = true;
    try {
      var present = false, invalid = false;
      var deskPhone = "";
      final approved = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (context, setDialog) => AlertDialog(
            title: Text(t('Check in patient', 'تسجيل وصول المريض')),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    key: const Key('reception-contact-phone'),
                    keyboardType: TextInputType.phone,
                    textDirection: TextDirection.ltr,
                    onChanged: (value) => deskPhone = value,
                    decoration: InputDecoration(
                      labelText: t(
                        'Patient phone with country code',
                        'هاتف المريض برمز الدولة',
                      ),
                    ),
                  ),
                  CheckboxListTile(
                    key: const ValueKey('reception-presence'),
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    value: present,
                    onChanged: (value) => setDialog(() {
                      present = value == true;
                      invalid = false;
                    }),
                    title: Text(
                      t(
                        'I have verified that this patient is physically at the clinic.',
                        'تحققت من أن هذا المريض حاضر فعليًا في العيادة.',
                      ),
                    ),
                  ),
                  if (invalid)
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        t(
                          'Enter the matching patient phone and verify physical presence.',
                          'أدخل هاتف المريض المطابق وتحقق من حضوره الفعلي.',
                        ),
                      ),
                    ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: Text(t('Go back', 'رجوع')),
              ),
              TextButton(
                onPressed: () {
                  if (!mounted) {
                    Navigator.pop(dialogContext, false);
                    return;
                  }
                  if (!present ||
                      normalizeContactPhone(deskPhone) == null ||
                      normalizeContactPhone(deskPhone) !=
                          normalizeContactPhone(row.patient.phone)) {
                    startNativeAction(
                      ref,
                      UsageEventScreenEnum.clinic,
                      UsageEventActionEnum.confirmArrival,
                    )(UsageEventOutcomeEnum.validation);
                    setDialog(() => invalid = true);
                    return;
                  }
                  Navigator.pop(dialogContext, true);
                },
                child: Text(t('Confirm check-in', 'تأكيد تسجيل الوصول')),
              ),
            ],
          ),
        ),
      );
      if (approved != true || !mounted) return;
      setState(() {
        _busy = true;
        _notice = null;
      });
      final cancel = CancelToken();
      _request = cancel;
      final finish = startNativeAction(
        ref,
        UsageEventScreenEnum.clinic,
        UsageEventActionEnum.confirmArrival,
      );
      try {
        final updated =
            (await ref
                    .read(clinicApiProvider(widget.uid))
                    .getReceptionApi()
                    .confirmAppointmentCheckIn(
                      clinicId: widget.clinic.clinicId,
                      appointmentId: row.appointment.id,
                      checkInConfirmation: CheckInConfirmation(
                        confirmPresent: true,
                        patientPhone: normalizeContactPhone(deskPhone)!,
                      ),
                      cancelToken: cancel,
                    ))
                .data;
        if (updated == null) {
          throw const FormatException('missing_staff_appointment');
        }
        final accepted =
            appointmentActionOutcome(
              AppointmentAction.checkIn,
              updated.appointment,
            ) ==
            UsageEventOutcomeEnum.success;
        if (mounted && !cancel.isCancelled) {
          setState(() {
            final index = _rows.indexWhere(
              (old) => old.appointment.id == row.appointment.id,
            );
            if (index >= 0) _rows[index] = updated;
            _notice = accepted ? 'saved' : 'changed';
          });
        }
        finish(
          cancel.isCancelled
              ? UsageEventOutcomeEnum.cancelled
              : accepted
              ? UsageEventOutcomeEnum.success
              : UsageEventOutcomeEnum.conflict,
        );
      } catch (error) {
        final outcome = nativeOutcome(error);
        finish(cancel.isCancelled ? UsageEventOutcomeEnum.cancelled : outcome);
        if (mounted && !cancel.isCancelled) {
          setState(() {
            if (outcome == UsageEventOutcomeEnum.permission) _loseAccess();
            _notice = outcome == UsageEventOutcomeEnum.conflict
                ? 'conflict'
                : 'failed';
          });
        }
      }
    } finally {
      _confirming = false;
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ar = ref.watch(appLanguageProvider) == 'ar',
        canConfirm =
            widget.clinic.isOwner ||
            widget.clinic.role == ClinicMembershipRoleEnum.receptionist;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_busy) const LinearProgressIndicator(),
        if (_notice != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
            child: Semantics(
              liveRegion: true,
              child: Text(switch (_notice) {
                'saved' => t('Patient checked in.', 'تم تسجيل وصول المريض.'),
                'changed' => t(
                  'This appointment has changed. Review its current status.',
                  'تغيّر هذا الموعد. راجع حالته الحالية.',
                ),
                'conflict' => t(
                  'This appointment is no longer eligible for check-in. Refresh the schedule.',
                  'لم يعد هذا الموعد مؤهلًا لتسجيل الوصول. حدّث الجدول.',
                ),
                _ => t(
                  'Check-in could not be confirmed. Review the appointment and try again.',
                  'تعذر تأكيد تسجيل الوصول. راجع الموعد وحاول مرة أخرى.',
                ),
              }),
            ),
          ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
            children: [
              if (!canConfirm)
                Text(
                  t(
                    'You can view your assigned appointments. Reception confirms physical check-in.',
                    'يمكنك عرض المواعيد المُعيّنة لك. يؤكد الاستقبال الحضور الفعلي.',
                  ),
                ),
              if (_denied)
                Text(
                  t(
                    'Your clinic access has changed. Reopen your workspace or ask the owner.',
                    'تغيّر وصولك للعيادة. أعد فتح مساحة العمل أو تواصل مع المالك.',
                  ),
                ),
              if (_failed && !_denied) ...[
                Text(
                  t(
                    'More appointments could not be loaded. Your current page is kept.',
                    'تعذر تحميل المزيد من المواعيد. احتفظنا بالصفحة الحالية.',
                  ),
                ),
                OutlinedButton(
                  onPressed: _busy ? null : _more,
                  child: Text(t('Try again', 'حاول مرة أخرى')),
                ),
              ],
              if (_rows.isEmpty && !_denied && !_failed)
                Text(
                  t(
                    'No appointments on this clinic day.',
                    'لا توجد مواعيد في هذا اليوم بالعيادة.',
                  ),
                ),
              for (final row in _rows)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          row.patient.name,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        Text(appointmentStatus(row.appointment.status, ar)),
                        if (row.appointment.kind ==
                                PatientAppointmentKindEnum.video &&
                            row.canManageConsultation == true &&
                            [
                              PatientAppointmentStatusEnum.scheduled,
                              PatientAppointmentStatusEnum.inConsultation,
                            ].contains(row.appointment.status))
                          OutlinedButton.icon(
                            icon: const Icon(Icons.video_call_outlined),
                            label: Text(
                              t('Open consultation', 'افتح الاستشارة'),
                            ),
                            onPressed: _busy
                                ? null
                                : () async {
                                    await Navigator.of(context).push(
                                      MaterialPageRoute<void>(
                                        settings: const RouteSettings(
                                          name: 'video',
                                        ),
                                        builder: (_) => NativeVideoScreen(
                                          uid: widget.uid,
                                          appointmentId: row.appointment.id,
                                          clinicId: widget.clinic.clinicId,
                                        ),
                                      ),
                                    );
                                  },
                          ),
                        NativeSlotCard(
                          slot: PublicSlot(
                            id: row.appointment.slotId,
                            publicName: row.appointment.practitioner.publicName,
                            publicNameAr:
                                row.appointment.practitioner.publicNameAr,
                            startsAt: row.appointment.startsAt,
                            endsAt: row.appointment.endsAt,
                            kind:
                                row.appointment.kind ==
                                    PatientAppointmentKindEnum.clinic
                                ? PublicSlotKindEnum.clinic
                                : PublicSlotKindEnum.video,
                          ),
                          zone: row.appointment.clinic.timezone,
                          arabic: ar,
                        ),
                        Text(t('Patient contact', 'التواصل مع المريض')),
                        SelectableText(
                          row.patient.email,
                          textDirection: TextDirection.ltr,
                        ),
                        if (row.patient.phone.isNotEmpty)
                          SelectableText(
                            row.patient.phone,
                            textDirection: TextDirection.ltr,
                          ),
                        const SizedBox(height: 12),
                        if (row.appointment.arrivalRequestedAt != null &&
                            row.appointment.status ==
                                PatientAppointmentStatusEnum.scheduled)
                          Text(
                            t(
                              'Patient has requested arrival. Verify physical presence before check-in.',
                              'أبلغ المريض بوصوله. تحقق من حضوره قبل تسجيل الوصول.',
                            ),
                          ),
                        if (!row.appointment.practitionerAvailable &&
                            [
                              PatientAppointmentStatusEnum.scheduled,
                              PatientAppointmentStatusEnum.checkedIn,
                            ].contains(row.appointment.status))
                          Text(
                            t(
                              'Arrange a clinician handover before checking the patient in.',
                              'رتّب تحويل الموعد لممارس آخر قبل تسجيل وصول المريض.',
                            ),
                          ),
                        if (canConfirm && eligible(row))
                          FilledButton(
                            onPressed: _busy ? null : () => _checkIn(row),
                            child: Text(
                              t('Check in patient', 'تسجيل وصول المريض'),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              if (_next != null && !_failed && !_denied)
                OutlinedButton(
                  onPressed: _busy ? null : _more,
                  child: Text(
                    t('Show more appointments', 'عرض المزيد من المواعيد'),
                  ),
                ),
              TextButton(
                onPressed: _busy ? null : widget.onRefresh,
                child: Text(t('Refresh schedule', 'تحديث الجدول')),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
