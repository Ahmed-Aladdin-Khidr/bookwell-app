import '../../office/presentation/native_office_screen.dart';
import '../../video/presentation/native_video_screen.dart';
import 'package:bookwell_sdk/bookwell_sdk.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/i18n/app_language.dart';
import '../../auth/data/auth_providers.dart';
import '../../availability/presentation/slot_card.dart';
import '../../appointments/presentation/appointment_status.dart';
import '../../queue/presentation/native_queue_screen.dart';
import '../data/notification_providers.dart';
import 'notification_copy.dart';
import 'notification_scaffold.dart';
import '../../../core/polling/native_foreground_poller.dart';

class NativeNotificationContextScreen extends ConsumerWidget {
  const NativeNotificationContextScreen({
    required this.uid,
    required this.clinicId,
    required this.appointmentId,
    super.key,
  });
  final String uid, appointmentId;
  final int clinicId;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ar = ref.watch(appLanguageProvider) == 'ar',
        identity = ref.watch(authIdentityProvider).asData?.value;
    String t(String en, String arabic) => ar ? arabic : en;
    if (identity?.uid != uid || identity?.verified != true) {
      return NotificationScaffold(
        ar: ar,
        child: Text(
          t(
            'Your access has changed. Sign in again.',
            'تغيّر وصولك. سجّل الدخول مجددًا.',
          ),
        ),
      );
    }
    final poller = ref.watch(
      notificationContextProvider(uid, clinicId, appointmentId),
    );
    return NotificationScaffold(
      ar: ar,
      child: ValueListenableBuilder(
        valueListenable: poller,
        builder: (context, state, _) {
          final data = state.data, a = data?.appointment;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                t('Appointment details', 'تفاصيل الموعد'),
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 16),
              if (state.failure != null)
                Semantics(
                  liveRegion: true,
                  child: Text(inboxFailure(state.failure!, ar)),
                ),
              if (data == null && state.failure == null)
                const Center(child: CircularProgressIndicator()),
              if (a != null) ...[
                Text(
                  ar && a.clinic.nameAr.isNotEmpty
                      ? a.clinic.nameAr
                      : a.clinic.name,
                ),
                const SizedBox(height: 12),
                Semantics(
                  liveRegion: true,
                  child: Text(appointmentStatus(a.status, ar)),
                ),
                NativeSlotCard(
                  slot: PublicSlot(
                    id: a.slotId,
                    publicName: a.practitioner.publicName,
                    publicNameAr: a.practitioner.publicNameAr,
                    startsAt: a.startsAt,
                    endsAt: a.endsAt,
                    kind: a.kind == PatientAppointmentKindEnum.clinic
                        ? PublicSlotKindEnum.clinic
                        : PublicSlotKindEnum.video,
                  ),
                  zone: a.clinic.timezone,
                  arabic: ar,
                ),
                if (data?.staff != null) ...[
                  Text(
                    data!.staff!.patient.name,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    data.staff!.patient.email,
                    textDirection: TextDirection.ltr,
                  ),
                  if (data.staff!.patient.phone.isNotEmpty)
                    Text(
                      data.staff!.patient.phone,
                      textDirection: TextDirection.ltr,
                    ),
                  const SizedBox(height: 16),
                ],
                if (data?.staff == null &&
                    a.kind == PatientAppointmentKindEnum.clinic)
                  OutlinedButton(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        settings: const RouteSettings(name: 'patient_queue'),
                        builder: (_) =>
                            NativePatientQueueScreen(uid: uid, appointment: a),
                      ),
                    ),
                    child: Text(
                      t('View clinic queue', 'عرض قائمة انتظار العيادة'),
                    ),
                  ),
                if (a.kind == PatientAppointmentKindEnum.video &&
                    [
                      PatientAppointmentStatusEnum.scheduled,
                      PatientAppointmentStatusEnum.inConsultation,
                    ].contains(a.status) &&
                    (data?.staff == null ||
                        (data?.clinic != null &&
                            data?.staff?.canManageConsultation == true)))
                  OutlinedButton.icon(
                    icon: const Icon(Icons.video_call_outlined),
                    label: Text(t('Open consultation', 'افتح الاستشارة')),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        settings: const RouteSettings(name: 'video'),
                        builder: (_) => NativeVideoScreen(
                          uid: uid,
                          appointmentId: a.id,
                          clinicId: data?.staff == null
                              ? null
                              : data?.clinic?.clinicId,
                        ),
                      ),
                    ),
                  ),
                if (data?.clinic != null)
                  OutlinedButton(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        settings: const RouteSettings(name: 'staff_queue'),
                        builder: (_) => NativeOfficeScreen(
                          queueFirst: true,
                          uid: uid,
                          clinic: data!.clinic!,
                        ),
                      ),
                    ),
                    child: Text(t('Live clinic desk', 'مكتب العيادة المباشر')),
                  ),
              ],
              const SizedBox(height: 20),
              OutlinedButton(
                onPressed: state.busy || state.failure == PollingFailure.denied
                    ? null
                    : poller.refresh,
                child: Text(
                  t('Refresh appointment details', 'تحديث تفاصيل الموعد'),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
