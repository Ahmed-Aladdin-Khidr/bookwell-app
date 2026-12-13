import 'package:bookwell_sdk/bookwell_sdk.dart';
import '../../../core/polling/native_foreground_poller.dart';

String notificationKind(InboxNotificationKindEnum kind, bool ar) =>
    switch (kind) {
      InboxNotificationKindEnum.appointmentBooked =>
        ar ? 'تم حجز موعد' : 'An appointment was booked',
      InboxNotificationKindEnum.arrivalRequested =>
        ar
            ? 'طلب مريض التحقق من حضوره'
            : 'A patient requested arrival verification',
      InboxNotificationKindEnum.patientCheckedIn =>
        ar ? 'تم تأكيد الحضور الفعلي' : 'Physical check-in was confirmed',
      InboxNotificationKindEnum.consultationStarted =>
        ar ? 'بدأت استشارة' : 'A consultation started',
      InboxNotificationKindEnum.consultationCompleted =>
        ar ? 'اكتملت استشارة' : 'A consultation was completed',
      InboxNotificationKindEnum.videoRequested =>
        ar
            ? 'طلب مريض استشارة فيديو'
            : 'A patient requested a video consultation',
      InboxNotificationKindEnum.videoAdmitted =>
        ar
            ? 'يمكنك الانضمام إلى استشارة الفيديو'
            : 'You can join your video consultation',
      InboxNotificationKindEnum.appointmentCancelled =>
        ar ? 'تم إلغاء موعد' : 'An appointment was cancelled',
    };
String inboxFailure(PollingFailure failure, bool ar) => switch (failure) {
  PollingFailure.stale =>
    ar
        ? 'التحديث غير متاح مؤقتًا. تظهر آخر بيانات مؤكدة أدناه.'
        : 'Updates are temporarily unavailable. The last confirmed inbox is shown below.',
  PollingFailure.denied =>
    ar
        ? 'تغيّر وصولك. سجّل الدخول مجددًا أو راجع العيادة.'
        : 'Your access has changed. Sign in again or check with the clinic.',
  PollingFailure.unavailable =>
    ar ? 'لم يعد هذا التحديث متاحًا.' : 'This update is no longer available.',
  PollingFailure.error =>
    ar
        ? 'تعذر تحميل تحديثاتك. حاول مجددًا.'
        : 'Your updates could not be loaded. Please try again.',
};
