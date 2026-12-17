import '../../patient_contact/domain/patient_contact.dart';
import 'package:bookwell_sdk/bookwell_sdk.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/analytics/native_usage_actions.dart';
import '../../../core/i18n/app_language.dart';
import '../../../core/network/api_providers.dart';
import '../../auth/data/auth_providers.dart';
import '../../profile/data/account_provider.dart';
import '../../availability/data/clinic_time.dart';
import '../../appointments/presentation/appointment_status.dart';
import '../../reception/data/clinic_day.dart';
import '../../../core/polling/native_foreground_poller.dart';
import '../data/queue_providers.dart';
import 'native_queue_screen.dart';
import '../../notifications/presentation/native_notification_action.dart';

enum ClinicalAction { checkIn, start, complete }

class NativeStaffQueueScreen extends ConsumerWidget {
  const NativeStaffQueueScreen({
    required this.uid,
    required this.clinic,
    super.key,
  });
  final String uid;
  final ClinicMembership clinic;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ar = ref.watch(appLanguageProvider) == 'ar',
        identity = ref.watch(authIdentityProvider).asData?.value;
    if (identity?.uid != uid || identity?.verified != true) {
      return QueueScaffold(
        ar: ar,
        child: Text(
          ar
              ? 'سجّل الدخول مجددًا أو تحقق من وصولك للعيادة.'
              : 'Sign in again or check your clinic access.',
        ),
      );
    }
    final account = ref.watch(accountProvider(uid));
    final memberships = account.asData?.value.clinics.where(
      (item) =>
          item.clinicId == clinic.clinicId &&
          (item.isOwner || item.role != ClinicMembershipRoleEnum.patient),
    );
    if (memberships == null || memberships.isEmpty) {
      return QueueScaffold(
        ar: ar,
        child: account.isLoading
            ? const Center(child: CircularProgressIndicator())
            : Text(
                ar ? 'تغير وصولك للعيادة.' : 'Your clinic access has changed.',
              ),
      );
    }
    final current = memberships.first;
    return _StaffSession(
      key: ValueKey(
        '$uid:${current.clinicId}:${current.role.name}:${current.isOwner}',
      ),
      uid: uid,
      clinic: current,
    );
  }
}

class _StaffSession extends ConsumerStatefulWidget {
  const _StaffSession({required this.uid, required this.clinic, super.key});
  final String uid;
  final ClinicMembership clinic;
  @override
  ConsumerState<_StaffSession> createState() => _StaffSessionState();
}

class _StaffSessionState extends ConsumerState<_StaffSession> {
  int _pages = 1;
  bool _busy = false;
  String? _notice;
  CancelToken? _request;
  String t(String en, String ar) =>
      ref.read(appLanguageProvider) == 'ar' ? ar : en;
  @override
  void dispose() {
    _request?.cancel();
    super.dispose();
  }

  List<ClinicalAction> actions(StaffAppointment row) {
    final a = row.appointment, c = widget.clinic, result = <ClinicalAction>[];
    final today =
        currentClinicDay(c.timezone) ==
        clinicCalendarDate(clinicInstant(a.startsAt, c.timezone));
    if (a.kind != PatientAppointmentKindEnum.clinic) return result;
    if ((c.isOwner || c.role == ClinicMembershipRoleEnum.receptionist) &&
        a.status == PatientAppointmentStatusEnum.scheduled &&
        a.practitionerAvailable &&
        today) {
      result.add(ClinicalAction.checkIn);
    }
    if (row.canManageConsultation == true) {
      if (a.status == PatientAppointmentStatusEnum.inConsultation) {
        result.add(ClinicalAction.complete);
      }
      if (a.status == PatientAppointmentStatusEnum.checkedIn &&
          a.checkedInAt != null &&
          today) {
        result.add(ClinicalAction.start);
      }
    }
    return result;
  }

  String label(ClinicalAction action) => switch (action) {
    ClinicalAction.checkIn => t('Check in patient', 'تسجيل وصول المريض'),
    ClinicalAction.start => t('Start consultation', 'بدء الاستشارة'),
    ClinicalAction.complete => t('Complete consultation', 'إكمال الاستشارة'),
  };
  Future<void> act(
    ClinicalAction action,
    StaffAppointment row,
    NativeForegroundPoller<StaffQueueWindow> poller,
  ) async {
    if (_busy || poller.value.busy || poller.value.failure != null) return;
    var present = false, validation = false;
    var deskPhone = "";
    final approved = await showDialog<bool>(
      context: context,
      builder: (context) => _ConfirmationAuthority(
        uid: widget.uid,
        clinic: widget.clinic,
        poller: poller,
        builder: () => StatefulBuilder(
          builder: (context, update) => AlertDialog(
            title: Text(label(action)),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(row.patient.name),
                  const SizedBox(height: 12),
                  Text(
                    action == ClinicalAction.checkIn
                        ? t(
                            'Verify this patient is physically at the clinic.',
                            'تحقق من حضور هذا المريض فعليًا في العيادة.',
                          )
                        : action == ClinicalAction.start
                        ? t(
                            'Confirm that you are starting this patient’s consultation.',
                            'أكد أنك تبدأ استشارة هذا المريض الآن.',
                          )
                        : t(
                            'Confirm that this consultation is complete.',
                            'أكد اكتمال هذه الاستشارة.',
                          ),
                  ),
                  if (action == ClinicalAction.checkIn)
                    TextField(
                      key: const Key('queue-contact-phone'),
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
                  if (action == ClinicalAction.checkIn)
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      title: Text(
                        t(
                          'I have verified physical presence.',
                          'تحققت من الحضور الفعلي.',
                        ),
                      ),
                      value: present,
                      onChanged: (value) =>
                          update(() => present = value == true),
                    ),
                  if (validation)
                    Text(
                      t(
                        'Enter the matching patient phone and verify physical presence.',
                        'أدخل هاتف المريض المطابق وتحقق من حضوره الفعلي.',
                      ),
                    ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: Text(t('Go back', 'رجوع')),
              ),
              FilledButton(
                onPressed: () {
                  if (action == ClinicalAction.checkIn &&
                      (!present ||
                          normalizeContactPhone(deskPhone) == null ||
                          normalizeContactPhone(deskPhone) !=
                              normalizeContactPhone(row.patient.phone))) {
                    startNativeAction(
                      ref,
                      UsageEventScreenEnum.queue,
                      UsageEventActionEnum.confirmArrival,
                    )(UsageEventOutcomeEnum.validation);
                    update(() => validation = true);
                    return;
                  }
                  Navigator.of(context).pop(true);
                },
                child: Text(t('Confirm', 'تأكيد')),
              ),
            ],
          ),
        ),
      ),
    );
    if (approved != true ||
        !mounted ||
        _busy ||
        poller.value.busy ||
        poller.value.failure != null) {
      return;
    }
    final matches = poller.value.data?.appointments.where(
      (item) => item.appointment.id == row.appointment.id,
    );
    if (matches == null ||
        matches.isEmpty ||
        !actions(matches.first).contains(action)) {
      setState(() => _notice = 'conflict');
      return;
    }
    setState(() {
      _busy = true;
      _notice = null;
    });
    final cancel = CancelToken();
    _request = cancel;
    final finish = startNativeAction(
      ref,
      UsageEventScreenEnum.queue,
      switch (action) {
        ClinicalAction.checkIn => UsageEventActionEnum.confirmArrival,
        ClinicalAction.start => UsageEventActionEnum.startConsultation,
        ClinicalAction.complete => UsageEventActionEnum.completeConsultation,
      },
    );
    try {
      final client = ref.read(clinicApiProvider(widget.uid)),
          clinicId = widget.clinic.clinicId,
          id = row.appointment.id;
      final result = switch (action) {
        ClinicalAction.checkIn =>
          (await client.getReceptionApi().confirmAppointmentCheckIn(
            clinicId: clinicId,
            appointmentId: id,
            checkInConfirmation: CheckInConfirmation(
              confirmPresent: true,
              patientPhone: normalizeContactPhone(deskPhone)!,
            ),
            cancelToken: cancel,
          )).data,
        ClinicalAction.start =>
          (await client.getConsultationsApi().startClinicConsultation(
            clinicId: clinicId,
            appointmentId: id,
            consultationStart: ConsultationStart(confirmStart: true),
            cancelToken: cancel,
          )).data,
        ClinicalAction.complete =>
          (await client.getConsultationsApi().completeClinicConsultation(
            clinicId: clinicId,
            appointmentId: id,
            consultationComplete: ConsultationComplete(confirmComplete: true),
            cancelToken: cancel,
          )).data,
      };
      if (result == null) throw const FormatException('missing_appointment');
      final a = result.appointment,
          success =
              a.kind == PatientAppointmentKindEnum.clinic &&
              switch (action) {
                ClinicalAction.checkIn =>
                  a.status == PatientAppointmentStatusEnum.checkedIn &&
                      a.checkedInAt != null,
                ClinicalAction.start =>
                  a.status == PatientAppointmentStatusEnum.inConsultation,
                ClinicalAction.complete =>
                  a.status == PatientAppointmentStatusEnum.completed,
              };
      finish(
        cancel.isCancelled
            ? UsageEventOutcomeEnum.cancelled
            : success
            ? UsageEventOutcomeEnum.success
            : UsageEventOutcomeEnum.conflict,
      );
      if (mounted && !cancel.isCancelled) {
        setState(() => _notice = success ? 'saved' : 'conflict');
        poller.refreshAfterChange();
      }
    } catch (error) {
      finish(
        cancel.isCancelled
            ? UsageEventOutcomeEnum.cancelled
            : nativeOutcome(error),
      );
      if (mounted && !cancel.isCancelled) {
        final code = error is DioException ? error.response?.statusCode : null;
        if (code == 401 || code == 403) {
          poller.blockAccess();
          setState(() => _notice = null);
        } else {
          setState(
            () => _notice = code == 409 || code == 404 ? 'conflict' : 'failed',
          );
          poller.refreshAfterChange();
        }
      }
    } finally {
      if (mounted && !cancel.isCancelled) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ar = ref.watch(appLanguageProvider) == 'ar',
        clinic = widget.clinic,
        poller = ref.watch(
          staffLiveQueueProvider(
            widget.uid,
            clinic.clinicId,
            '${clinic.role.name}:${clinic.isOwner}',
            _pages,
          ),
        );
    return QueueScaffold(
      ar: ar,
      actions: const [NativeNotificationAction()],
      child: ValueListenableBuilder(
        valueListenable: poller,
        builder: (context, state, _) {
          final data = state.data;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                t('Live clinic desk', 'مكتب العيادة المباشر'),
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 12),
              Text(
                t(
                  'Arrival requests need reception verification. Waiting counts include confirmed physical check-ins only.',
                  'يتحقق الاستقبال من طلبات الوصول. يشمل عدد المنتظرين الحضور الفعلي المؤكد فقط.',
                ),
              ),
              const SizedBox(height: 12),
              if (_notice != null && state.failure != PollingFailure.denied)
                Semantics(
                  liveRegion: true,
                  child: Text(switch (_notice) {
                    'saved' => t(
                      'The appointment was updated.',
                      'تم تحديث الموعد.',
                    ),
                    'conflict' => t(
                      'This appointment has changed. Review the refreshed queue.',
                      'تغيّر هذا الموعد. راجع قائمة الانتظار المحدّثة.',
                    ),
                    _ => t(
                      'The update could not be confirmed. Refresh before retrying.',
                      'تعذر تأكيد التحديث. حدّث القائمة قبل المحاولة مجددًا.',
                    ),
                  }),
                ),
              QueueContents(
                ar: ar,
                zone: clinic.timezone,
                queue: data?.queue,
                busy: state.busy || _busy,
                failure: state.failure,
                refresh: poller.refresh,
              ),
              if (data != null) ...[
                const SizedBox(height: 20),
                Text(
                  '${t('Awaiting arrival verification', 'بانتظار التحقق من الحضور')}: ${data.arrivalRequests}',
                ),
                const SizedBox(height: 12),
                if (data.appointments.isEmpty)
                  Text(
                    t(
                      'No patients awaiting action at the clinic.',
                      'لا يوجد مرضى بانتظار إجراء في العيادة.',
                    ),
                  ),
                for (final row in data.appointments)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            row.patient.name,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 8),
                          Text(appointmentStatus(row.appointment.status, ar)),
                          const SizedBox(height: 8),
                          Text(
                            row.patient.email,
                            textDirection: TextDirection.ltr,
                          ),
                          if (row.patient.phone.isNotEmpty)
                            Text(
                              row.patient.phone,
                              textDirection: TextDirection.ltr,
                            ),
                          const SizedBox(height: 12),
                          for (final action in actions(row))
                            Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: FilledButton(
                                onPressed:
                                    _busy || state.busy || state.failure != null
                                    ? null
                                    : () => act(action, row, poller),
                                child: Text(label(action)),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                if (data.nextAfter != null)
                  OutlinedButton(
                    onPressed: _busy || state.busy
                        ? null
                        : () => setState(() => _pages++),
                    child: Text(
                      t('Show more patients', 'عرض المزيد من المرضى'),
                    ),
                  ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _ConfirmationAuthority extends ConsumerWidget {
  const _ConfirmationAuthority({
    required this.uid,
    required this.clinic,
    required this.poller,
    required this.builder,
  });
  final String uid;
  final ClinicMembership clinic;
  final NativeForegroundPoller<StaffQueueWindow> poller;
  final Widget Function() builder;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final identity = ref.watch(authIdentityProvider).asData?.value,
        account = ref.watch(accountProvider(uid)).asData?.value,
        ar = ref.watch(appLanguageProvider) == 'ar';
    final matches = account?.clinics.where(
      (item) =>
          item.clinicId == clinic.clinicId &&
          item.role == clinic.role &&
          item.isOwner == clinic.isOwner,
    );
    final allowed =
        identity?.uid == uid &&
        identity?.verified == true &&
        matches?.isNotEmpty == true;
    return ValueListenableBuilder(
      valueListenable: poller,
      builder: (context, state, _) =>
          allowed && state.failure != PollingFailure.denied
          ? builder()
          : AlertDialog(
              content: Text(
                ar ? 'تغير وصولك للعيادة.' : 'Your clinic access has changed.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: Text(ar ? 'إغلاق' : 'Close'),
                ),
              ],
            ),
    );
  }
}
