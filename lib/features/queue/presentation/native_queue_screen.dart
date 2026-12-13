import 'package:bookwell_sdk/bookwell_sdk.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/analytics/usage_preferences_sheet.dart';
import '../../../core/branding/bookwell_brand.dart';
import '../../../core/i18n/app_language.dart';
import '../../auth/data/auth_providers.dart';
import '../../availability/data/clinic_time.dart';
import '../../../core/polling/native_foreground_poller.dart';
import '../data/queue_providers.dart';
import '../../notifications/presentation/native_notification_action.dart';

class NativePublicQueueScreen extends ConsumerWidget {
  const NativePublicQueueScreen({required this.clinic, super.key});
  final PublicClinic clinic;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ar = ref.watch(appLanguageProvider) == 'ar',
        poller = ref.watch(publicLiveQueueProvider(clinic.slug));
    return QueueScaffold(
      ar: ar,
      child: ValueListenableBuilder(
        valueListenable: poller,
        builder: (context, state, _) => QueueContents(
          ar: ar,
          zone: clinic.timezone,
          queue: state.data,
          busy: state.busy,
          failure: state.failure,
          refresh: poller.refresh,
        ),
      ),
    );
  }
}

class NativePatientQueueScreen extends ConsumerWidget {
  const NativePatientQueueScreen({
    required this.uid,
    required this.appointment,
    super.key,
  });
  final String uid;
  final PatientAppointment appointment;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ar = ref.watch(appLanguageProvider) == 'ar',
        identity = ref.watch(authIdentityProvider).asData?.value;
    if (identity?.uid != uid || identity?.verified != true) {
      return QueueScaffold(
        ar: ar,
        child: Text(
          ar
              ? 'تغير وصولك. سجّل الدخول مجددًا.'
              : 'Your access has changed. Sign in again.',
        ),
      );
    }
    final poller = ref.watch(patientLiveQueueProvider(uid, appointment.id));
    return QueueScaffold(
      ar: ar,
      actions: const [NativeNotificationAction()],
      child: ValueListenableBuilder(
        valueListenable: poller,
        builder: (context, state, _) => QueueContents(
          ar: ar,
          zone: appointment.clinic.timezone,
          queue: state.data?.queue,
          mine: state.data,
          busy: state.busy,
          failure: state.failure,
          refresh: poller.refresh,
        ),
      ),
    );
  }
}

class QueueScaffold extends StatelessWidget {
  const QueueScaffold({
    required this.ar,
    required this.child,
    this.actions = const [],
    super.key,
  });
  final bool ar;
  final Widget child;
  final List<Widget> actions;
  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
    child: Scaffold(
      appBar: AppBar(
        title: const BookwellBrand(),
        actions: [
          ...actions,
          const UsageLanguageAction(),
          const UsagePrivacyAction(),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
              children: [child],
            ),
          ),
        ),
      ),
    ),
  );
}

class QueueContents extends StatelessWidget {
  const QueueContents({
    required this.ar,
    required this.zone,
    required this.queue,
    required this.busy,
    required this.failure,
    required this.refresh,
    this.mine,
    super.key,
  });
  final bool ar, busy;
  final String zone;
  final ClinicQueue? queue;
  final MyAppointmentQueue? mine;
  final PollingFailure? failure;
  final VoidCallback refresh;
  @override
  Widget build(BuildContext context) {
    String t(String en, String arabic) => ar ? arabic : en;
    final own = mine;
    String? ownText;
    if (own != null) {
      ownText = switch (own.status) {
        MyAppointmentQueueStatusEnum.inConsultation => t(
          'Your consultation is in progress.',
          'استشارتك جارية الآن.',
        ),
        MyAppointmentQueueStatusEnum.completed => t(
          'Your visit is complete.',
          'اكتملت زيارتك.',
        ),
        MyAppointmentQueueStatusEnum.cancelled => t(
          'This appointment is cancelled.',
          'تم إلغاء هذا الموعد.',
        ),
        MyAppointmentQueueStatusEnum.noShow => t(
          'This appointment was marked as missed. Contact the clinic if you need help.',
          'تم تسجيل الموعد كموعد فائت. تواصل مع العيادة إذا احتجت للمساعدة.',
        ),
        _ =>
          !own.practitionerAvailable
              ? t(
                  'Please speak to reception about your clinician’s availability.',
                  'تحدث مع الاستقبال للتحقق من توفر ممارسك الصحي.',
                )
              : !own.isCurrentClinicDay
              ? t(
                  'Queue positions are available on your appointment day.',
                  'يظهر ترتيب الانتظار في يوم موعدك.',
                )
              : own.position != null
              ? t(
                  'Your place in your clinician’s waiting queue: ${own.position}',
                  'ترتيبك في قائمة انتظار ممارسك الصحي: ${own.position}',
                )
              : t(
                  'Reception needs to confirm your physical check-in before you join the queue.',
                  'يجب أن يؤكد الاستقبال حضورك الفعلي قبل انضمامك للانتظار.',
                ),
      };
    }
    final error = switch (failure) {
      PollingFailure.stale => t(
        'Updates are temporarily unavailable. The last confirmed queue is shown below.',
        'التحديث غير متاح مؤقتًا. تظهر آخر بيانات مؤكدة أدناه.',
      ),
      PollingFailure.denied => t(
        'Your access has changed. Sign in again or check with the clinic.',
        'تغير وصولك. سجّل الدخول مجددًا أو راجع العيادة.',
      ),
      PollingFailure.unavailable => t(
        'This queue is no longer available.',
        'لم تعد قائمة الانتظار هذه متاحة.',
      ),
      PollingFailure.error => t(
        'The queue could not be loaded. Please try again.',
        'تعذر تحميل قائمة الانتظار. حاول مجددًا.',
      ),
      null => null,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          t(
            own == null ? 'At the clinic now' : 'Your clinic queue',
            own == null ? 'في العيادة الآن' : 'دورك في العيادة',
          ),
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 16),
        if (error != null) ...[
          Semantics(liveRegion: true, child: Text(error)),
          const SizedBox(height: 16),
        ],
        if (ownText != null) ...[
          Semantics(
            liveRegion: true,
            child: Text(
              ownText,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          const SizedBox(height: 12),
        ],
        if (own?.clinicianInConsultation == true &&
            own?.status == MyAppointmentQueueStatusEnum.checkedIn) ...[
          Text(
            t(
              'Your clinician is with a patient.',
              'ممارسك الصحي مع مريض حاليًا.',
            ),
          ),
          const SizedBox(height: 12),
        ],
        if (queue != null) ...[
          Text(t('Across the clinic', 'في العيادة بالكامل')),
          const SizedBox(height: 12),
          Semantics(
            liveRegion: true,
            child: Column(
              children: [
                _QueueCount(
                  label: t(
                    'Waiting at the clinic',
                    'في انتظار الدخول بالعيادة',
                  ),
                  count: queue!.waiting,
                ),
                const SizedBox(height: 12),
                _QueueCount(
                  label: t('With a clinician', 'مع الممارس الصحي'),
                  count: queue!.inConsultation,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(
            '${t('Updated', 'آخر تحديث')}: ${MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay.fromDateTime(clinicInstant(queue!.generatedAt, zone)))} · ${t('Clinic time', 'توقيت العيادة')}',
          ),
          const SizedBox(height: 12),
          Text(
            t(
              'Queue order can change when the clinic updates appointments. This is not an estimated waiting time.',
              'قد يتغير ترتيب الانتظار عندما تحدّث العيادة المواعيد. هذا ليس تقديرًا لوقت الانتظار.',
            ),
          ),
        ] else if (busy)
          const Center(child: CircularProgressIndicator()),
        const SizedBox(height: 20),
        OutlinedButton(
          onPressed: busy || failure == PollingFailure.denied ? null : refresh,
          child: Text(
            t(
              busy ? 'Updating…' : 'Refresh queue',
              busy ? 'جارٍ التحديث…' : 'تحديث قائمة الانتظار',
            ),
          ),
        ),
      ],
    );
  }
}

class _QueueCount extends StatelessWidget {
  const _QueueCount({required this.label, required this.count});
  final String label;
  final int count;
  @override
  Widget build(BuildContext context) => Card(
    color: const Color(0xffedf5f2),
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: SizedBox(
        width: double.infinity,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label),
            const SizedBox(height: 8),
            Text('$count', style: Theme.of(context).textTheme.headlineMedium),
          ],
        ),
      ),
    ),
  );
}
