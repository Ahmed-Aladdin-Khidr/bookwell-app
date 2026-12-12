import 'package:bookwell_sdk/bookwell_sdk.dart';

String appointmentStatus(PatientAppointmentStatusEnum status, bool ar) =>
    switch (status) {
      PatientAppointmentStatusEnum.scheduled => ar ? 'محجوز' : 'Booked',
      PatientAppointmentStatusEnum.checkedIn =>
        ar ? 'تم تسجيل الوصول' : 'Checked in',
      PatientAppointmentStatusEnum.inConsultation =>
        ar ? 'الاستشارة جارية' : 'In consultation',
      PatientAppointmentStatusEnum.completed => ar ? 'مكتمل' : 'Completed',
      PatientAppointmentStatusEnum.cancelled => ar ? 'ملغى' : 'Cancelled',
      PatientAppointmentStatusEnum.noShow =>
        ar ? 'لم يحضر' : 'Missed appointment',
    };
