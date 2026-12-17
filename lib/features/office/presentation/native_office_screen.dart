import 'package:url_launcher/url_launcher.dart';
import '../../notifications/presentation/native_notification_action.dart';
import 'package:bookwell_sdk/bookwell_sdk.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/analytics/native_usage_actions.dart';
import '../../../core/analytics/usage_preferences_sheet.dart';
import '../../../core/branding/bookwell_brand.dart';
import '../../../core/i18n/app_language.dart';
import '../../../core/polling/native_foreground_poller.dart';
import '../../auth/data/auth_providers.dart';
import '../../profile/data/account_provider.dart';
import '../../patient_contact/domain/patient_contact.dart';
import '../../availability/data/clinic_time.dart';
import '../../reception/data/clinic_day.dart';
import '../../reception/presentation/native_reception_screen.dart';
import '../data/office_gateway.dart';
import '../domain/office_models.dart';
import 'office_review_dialog.dart';
import 'office_booking_form.dart';

class NativeOfficeScreen extends ConsumerWidget {
  const NativeOfficeScreen({
    super.key,
    required this.uid,
    required this.clinic,
    this.initialDay,
    this.queueFirst = false,
  });
  final String uid;
  final ClinicMembership clinic;
  final String? initialDay;
  final bool queueFirst;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ar = ref.watch(appLanguageProvider) == 'ar',
        identity = ref.watch(authIdentityProvider).asData?.value;
    if (identity?.uid != uid || identity?.verified != true) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(
          child: Text(
            ar
                ? 'سجّل الدخول مجددًا للتحقق من صلاحيات العيادة.'
                : 'Sign in again to check your clinic access.',
          ),
        ),
      );
    }
    final account = ref.watch(accountProvider(uid)),
        members = account.asData?.value.clinics.where(
          (c) =>
              c.clinicId == clinic.clinicId &&
              (c.isOwner || c.role != ClinicMembershipRoleEnum.patient),
        );
    if (members == null || members.isEmpty) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(
          child: account.isLoading
              ? const CircularProgressIndicator()
              : Text(
                  ar
                      ? 'تغير وصولك للعيادة.'
                      : 'Your clinic access has changed.',
                ),
        ),
      );
    }
    final current = members.first;
    return _OfficeSession(
      key: ValueKey(
        '$uid:${current.clinicId}:${current.role.name}:${current.isOwner}:${current.timezone}',
      ),
      uid: uid,
      clinic: current,
      initialDay: initialDay,
      queueFirst: queueFirst,
    );
  }
}

class _OfficeSession extends ConsumerStatefulWidget {
  const _OfficeSession({
    super.key,
    required this.uid,
    required this.clinic,
    this.initialDay,
    required this.queueFirst,
  });
  final String uid;
  final ClinicMembership clinic;
  final String? initialDay;
  final bool queueFirst;
  @override
  ConsumerState<_OfficeSession> createState() => _OfficeState();
}

class _OfficeState extends ConsumerState<_OfficeSession> {
  late String day =
      widget.initialDay ?? currentClinicDay(widget.clinic.timezone);
  late bool queueView = widget.queueFirst;
  late final gateway = ref.read(
    officeGatewayProvider((uid: widget.uid, clinicId: widget.clinic.clinicId)),
  );
  late final poller = NativeForegroundPoller<OfficeDeskData>(
    load: (cancel) => gateway.load(
      clinicDayWindow(day, widget.clinic.timezone),
      cancel,
      appointmentPages: appointmentPages,
      slotPages: slotPages,
      queuePages: queuePages,
    ),
    begin: (refresh) => startNativeAction(
      ref,
      UsageEventScreenEnum.queue,
      refresh
          ? UsageEventActionEnum.refreshQueue
          : UsageEventActionEnum.viewQueue,
    ),
  );
  final search = TextEditingController();
  List<DeskRecord>? found;
  String? notice;
  bool busy = false;
  int appointmentPages = 1, slotPages = 1, queuePages = 1;
  CancelToken? request;
  bool get operate =>
      widget.clinic.isOwner ||
      widget.clinic.role == ClinicMembershipRoleEnum.receptionist;
  String t(String en, String ar) =>
      ref.read(appLanguageProvider) == 'ar' ? ar : en;
  @override
  void initState() {
    super.initState();
    poller.addListener(guard);
    poller.start();
  }

  void guard() {
    if (poller.value.failure == PollingFailure.denied) {
      request?.cancel();
      search.clear();
      if (mounted) {
        setState(() {
          found = null;
          notice = null;
        });
      }
    }
  }

  @override
  void dispose() {
    request?.cancel();
    poller.removeListener(guard);
    poller.dispose();
    search.dispose();
    super.dispose();
  }

  String time(int stamp) {
    final instant = clinicInstant(stamp, widget.clinic.timezone),
        local = MaterialLocalizations.of(context);
    return '${local.formatMediumDate(instant)} ${TimeOfDay.fromDateTime(instant).format(context)}';
  }

  void more(String kind) {
    setState(() {
      if (kind == 'queue') {
        queuePages++;
      } else if (kind == 'slots') {
        slotPages++;
      } else {
        appointmentPages++;
      }
    });
    poller.refreshAfterChange();
  }

  Future<void> chooseDay() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.parse(day),
      firstDate: DateTime(1970, 1, 2),
      lastDate: DateTime(2100, 12, 31),
    );
    if (!mounted || picked == null) return;
    setState(() {
      day = clinicCalendarDate(picked);
      found = null;
      appointmentPages = 1;
      slotPages = 1;
      queuePages = 1;
    });
    poller.value = const NativePollingSnapshot<OfficeDeskData>();
    poller.refreshAfterChange();
  }

  Future<bool> review({
    required List<Widget> Function(bool) content,
    required Future<void> Function(CancelToken, String?, String?) apply,
    String? ackEn,
    String? ackAr,
    String? expectedPhone,
    bool collectName = false,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => OfficeReviewDialog(
        uid: widget.uid,
        clinic: widget.clinic,
        poller: poller,
        content: content,
        apply: apply,
        ackEn: ackEn,
        ackAr: ackAr,
        expectedPhone: expectedPhone,
        collectName: collectName,
      ),
    );
    if (!mounted) return false;
    if (result == true) {
      setState(() {
        found = null;
        notice = t(
          'Saved. Review the refreshed clinic records.',
          'تم الحفظ. راجع سجلات العيادة المحدّثة.',
        );
      });
    }
    poller.refreshAfterChange();
    return result == true;
  }

  Future<bool> create(OfficeDraft draft) => review(
    content: (ar) => [
      Text(draft.contact.name),
      Text(draft.contact.phone, textDirection: TextDirection.ltr),
      Text(
        draft.present
            ? (ar
                  ? 'سيُضاف المريض الحاضر إلى الدور.'
                  : 'Adds this physically present patient to the queue.')
            : (ar
                  ? 'يُحجز الوقت دون تسجيل حضور.'
                  : 'Reserves the time without marking arrival.'),
      ),
      if (draft.previous != null) ...[
        Text(
          ar
              ? 'استبدال حجز لم يحضر صاحبه:'
              : 'Replaces an unarrived reservation:',
        ),
        Text(draft.previous!.name),
        Text(draft.previous!.phone, textDirection: TextDirection.ltr),
        Text(
          ar
              ? 'يُحفظ السجل الأصلي. لا تُرسل مكالمة أو رسالة تلقائيًا.'
              : 'Original history is retained. No automatic call or SMS is sent.',
        ),
      ],
    ],
    ackEn: draft.previous == null
        ? null
        : 'I reviewed the replacement and will follow up by phone.',
    ackAr: draft.previous == null ? null : 'راجعت الاستبدال وسأتابع هاتفيًا.',
    apply: (cancel, _, _) => gateway.create(draft, cancel),
  );
  Future<void> action(DeskRecord row, DeskAction action) async {
    final intent = newOfficeIntent();
    await review(
      content: (ar) => [
        Text(row.name),
        Text(row.phone, textDirection: TextDirection.ltr),
        Text(time(row.startsAt)),
        Text(
          action == DeskAction.confirm
              ? (ar
                    ? 'تأكيد الحجز مسبقًا دون تسجيل حضور.'
                    : 'Confirm ahead without asserting physical presence.')
              : action == DeskAction.arrive
              ? (ar
                    ? 'طابق الهاتف المُقدّم وأكد الحضور الفعلي.'
                    : 'Match the supplied phone and confirm physical presence.')
              : action == DeskAction.reject
              ? (ar
                    ? 'إلغاء الحجز مع حفظ السجل للمتابعة الهاتفية اليدوية. لا اتصال تلقائي.'
                    : 'Cancel this reservation and retain its history for manual phone follow-up. No automatic call.')
              : action == DeskAction.start
              ? (ar
                    ? 'تأكيد بدء استشارة هذا المريض.'
                    : 'Confirm starting this patient’s consultation.')
              : (ar
                    ? 'تأكيد اكتمال الاستشارة.'
                    : 'Confirm this consultation is complete.'),
        ),
      ],
      expectedPhone: action == DeskAction.arrive ? row.phone : null,
      collectName: action == DeskAction.arrive && row.name.trim().isEmpty,
      ackEn: action == DeskAction.arrive
          ? 'This patient is physically at the clinic.'
          : action == DeskAction.reject
          ? 'I will follow up with the patient by phone.'
          : null,
      ackAr: action == DeskAction.arrive
          ? 'هذا المريض حاضر فعليًا في العيادة.'
          : action == DeskAction.reject
          ? 'سأتابع مع المريض هاتفيًا.'
          : null,
      apply: (cancel, phone, name) => gateway.act(
        row,
        action,
        intent,
        cancel,
        phone: phone,
        patientName: name,
      ),
    );
  }

  Future<void> lookup() async {
    if (busy) return;
    final phone = normalizeContactPhone(search.text);
    if (phone == null) {
      setState(
        () => notice = t('Include the country code.', 'أدخل رمز الدولة.'),
      );
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => busy = true);
    final cancel = CancelToken();
    request = cancel;
    try {
      final result = await gateway.lookup(phone, cancel);
      if (mounted && !cancel.isCancelled) {
        setState(() {
          found = result.records;
          notice = result.truncated
              ? t(
                  'More matches exist. Review appointments by clinic day to see additional records.',
                  'توجد نتائج إضافية. راجع المواعيد حسب يوم العيادة لرؤية بقية السجلات.',
                )
              : null;
        });
      }
    } catch (error) {
      if (mounted && !cancel.isCancelled) {
        final code = error is DioException ? error.response?.statusCode : null;
        if (code == 401 || code == 403) {
          poller.blockAccess();
        } else {
          setState(
            () => notice = t(
              'Could not search. Refresh and try again.',
              'تعذر البحث. حدّث البيانات وحاول مجددًا.',
            ),
          );
        }
      }
    } finally {
      if (mounted && !cancel.isCancelled) setState(() => busy = false);
    }
  }

  void phoneUnavailable() {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          t(
            'Could not open the phone app. Copy the number to call manually.',
            'تعذر فتح تطبيق الهاتف. انسخ الرقم للاتصال يدويًا.',
          ),
        ),
      ),
    );
  }

  Future<void> callPatient(String number) async {
    try {
      final opened = await launchUrl(
        Uri(scheme: 'tel', path: number),
        mode: LaunchMode.externalApplication,
      );
      if (!opened) phoneUnavailable();
    } catch (_) {
      phoneUnavailable();
    }
  }

  String? dialNumber(DeskRecord row) {
    final value =
        normalizeContactPhone(row.phone) ??
        row.phone.replaceAll(RegExp(r'[\s()\-]'), '');
    return RegExp(r'^\+?[0-9]{6,15}$').hasMatch(value) ? value : null;
  }

  String status(DeskRecord row) => switch (row.status) {
    'scheduled' =>
      row.confirmed == null
          ? t('Reserved', 'محجوز')
          : t(
              'Confirmed ahead · arrival separate',
              'مؤكد مسبقًا · الحضور منفصل',
            ),
    'checked_in' => t('At the clinic', 'حاضر في العيادة'),
    'in_consultation' => t('With clinician', 'مع الطبيب'),
    'completed' => t('Completed', 'مكتمل'),
    'cancelled' => t(
      'Cancelled · follow up when requested',
      'ملغى · متابعة عند الطلب',
    ),
    _ => t('Did not arrive', 'لم يحضر'),
  };
  bool arrivalDay(DeskRecord row) =>
      clinicCalendarDate(clinicInstant(row.startsAt, widget.clinic.timezone)) ==
      currentClinicDay(widget.clinic.timezone);
  Widget card(DeskRecord row, OfficeDeskData data, bool blocked) => Card(
    key: ValueKey('office-row-${row.source.name}-${row.id}'),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(row.name, style: Theme.of(context).textTheme.titleMedium),
          SelectableText(row.phone, textDirection: TextDirection.ltr),
          Text(time(row.startsAt)),
          Text(status(row)),
          if (row.status == 'scheduled' && !arrivalDay(row))
            Text(
              t(
                'Arrival is confirmed on the appointment’s clinic day.',
                'يُؤكد الحضور في يوم الموعد حسب توقيت العيادة.',
              ),
            ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (operate &&
                  row.status == 'cancelled' &&
                  dialNumber(row) != null)
                OutlinedButton.icon(
                  onPressed: () => callPatient(dialNumber(row)!),
                  icon: const Icon(Icons.phone_outlined),
                  label: Text(t('Call patient', 'الاتصال بالمريض')),
                ),
              if (operate && row.status == 'scheduled') ...[
                OutlinedButton(
                  key: ValueKey('office-confirm-${row.id}'),
                  onPressed: blocked
                      ? null
                      : () => action(row, DeskAction.confirm),
                  child: Text(t('Confirm booking ahead', 'تأكيد الحجز مسبقًا')),
                ),
                FilledButton(
                  key: ValueKey('office-arrive-${row.id}'),
                  onPressed: blocked || !arrivalDay(row)
                      ? null
                      : () => action(row, DeskAction.arrive),
                  child: Text(
                    t('Confirm arrival by phone', 'تأكيد الحضور بالهاتف'),
                  ),
                ),
                TextButton(
                  key: ValueKey('office-reject-${row.id}'),
                  onPressed: blocked
                      ? null
                      : () => action(row, DeskAction.reject),
                  child: Text(
                    t('Reject · phone follow-up', 'رفض · متابعة هاتفية'),
                  ),
                ),
              ],
              if (operate &&
                  queueView &&
                  data.policy == 'managed' &&
                  row.status == 'checked_in')
                OutlinedButton(
                  key: ValueKey('office-next-${row.id}'),
                  onPressed: blocked
                      ? null
                      : () {
                          final intent = newOfficeIntent();
                          review(
                            content: (ar) => [
                              Text(row.name),
                              Text(
                                ar
                                    ? 'اجعله التالي بين الحاضرين دون مقاطعة استشارة.'
                                    : 'Move this present patient next without interrupting a consultation.',
                              ),
                            ],
                            apply: (cancel, _, _) => gateway.next(
                              row,
                              data.revision,
                              intent,
                              cancel,
                            ),
                          );
                        },
                  child: Text(t('Move next', 'اجعله التالي')),
                ),
              if (row.clinical &&
                  ['checked_in', 'in_consultation'].contains(row.status) &&
                  (row.status == 'in_consultation' || arrivalDay(row)))
                FilledButton(
                  key: ValueKey('office-consult-${row.id}'),
                  onPressed: blocked
                      ? null
                      : () => action(
                          row,
                          row.status == 'checked_in'
                              ? DeskAction.start
                              : DeskAction.complete,
                        ),
                  child: Text(
                    row.status == 'checked_in'
                        ? t('Start consultation', 'بدء الاستشارة')
                        : t('Complete consultation', 'إكمال الاستشارة'),
                  ),
                ),
            ],
          ),
        ],
      ),
    ),
  );
  @override
  Widget build(BuildContext context) {
    final ar = ref.watch(appLanguageProvider) == 'ar';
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
          child: ValueListenableBuilder(
            valueListenable: poller,
            builder: (context, snapshot, _) {
              if (snapshot.failure == PollingFailure.denied) {
                return Center(
                  child: Text(
                    t(
                      'Clinic access changed. Sign in again.',
                      'تغيرت صلاحيات العيادة. سجّل الدخول مجددًا.',
                    ),
                  ),
                );
              }
              final data = snapshot.data,
                  blocked =
                      busy ||
                      snapshot.busy ||
                      snapshot.failure != null ||
                      data == null;
              final records = found ?? data?.records ?? <DeskRecord>[],
                  live = [...?data?.present]
                    ..removeWhere(
                      (r) =>
                          !['checked_in', 'in_consultation'].contains(r.status),
                    );
              live.sort((a, b) {
                final first = (a.status == 'in_consultation' ? 0 : 1).compareTo(
                  b.status == 'in_consultation' ? 0 : 1,
                );
                return first != 0
                    ? first
                    : a.rank != b.rank
                    ? a.rank.compareTo(b.rank)
                    : a.id != b.id
                    ? a.id.compareTo(b.id)
                    : a.source.name.compareTo(b.source.name);
              });
              return Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 760),
                  child: ListView(
                    padding: const EdgeInsets.all(20),
                    children: [
                      Text(
                        t('Your clinic. Your queue.', 'عيادتك. وطابورك.'),
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      Text(
                        t(
                          'A reservation holds the time. Booking confirmation and physical arrival are separate.',
                          'يحجز الطلب الوقت. تأكيد الحجز والحضور الفعلي خطوتان منفصلتان.',
                        ),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          OutlinedButton(
                            key: const Key('office-desk-tab'),
                            onPressed: () => setState(() => queueView = false),
                            child: Text(t('Office desk', 'مكتب العيادة')),
                          ),
                          OutlinedButton(
                            key: const Key('office-queue-tab'),
                            onPressed: () => setState(() => queueView = true),
                            child: Text(t('Present queue', 'طابور الحضور')),
                          ),
                          IconButton(
                            key: const Key('office-refresh'),
                            tooltip: t('Refresh', 'تحديث'),
                            onPressed: busy
                                ? null
                                : () {
                                    setState(() => found = null);
                                    poller.refreshAfterChange();
                                  },
                            icon: const Icon(Icons.refresh),
                          ),
                        ],
                      ),
                      if (notice != null)
                        Semantics(liveRegion: true, child: Text(notice!)),
                      if (snapshot.failure != null)
                        Text(
                          t(
                            'Actions pause until fresh clinic records are available.',
                            'تتوقف الإجراءات حتى تتاح سجلات حديثة.',
                          ),
                        ),
                      if (snapshot.busy) const LinearProgressIndicator(),
                      if (data != null && queueView) ...[
                        Text(
                          '${t("Waiting", "بانتظار الطبيب")}: ${data.queue.waiting} · ${t("In consultation", "مع الطبيب")}: ${data.queue.inConsultation}',
                        ),
                        if (widget.clinic.isOwner)
                          DropdownButtonFormField<String>(
                            key: ValueKey('office-policy-${data.policy}'),
                            initialValue: data.policy,
                            isExpanded: true,
                            decoration: InputDecoration(
                              labelText: t(
                                'Clinic queue policy',
                                'سياسة دور العيادة',
                              ),
                            ),
                            items: [
                              DropdownMenuItem(
                                value: 'arrival',
                                child: Text(
                                  t('First confirmed arrival', 'أول حضور مؤكد'),
                                ),
                              ),
                              DropdownMenuItem(
                                value: 'managed',
                                child: Text(
                                  t(
                                    'Clinic-managed order',
                                    'ترتيب يحدده المكتب',
                                  ),
                                ),
                              ),
                            ],
                            onChanged: blocked
                                ? null
                                : (value) {
                                    if (value == null || value == data.policy) {
                                      return;
                                    }
                                    final intent = newOfficeIntent();
                                    review(
                                      content: (ar) => [
                                        Text(
                                          value == 'arrival'
                                              ? (ar
                                                    ? 'الترتيب حسب الحضور المؤكد.'
                                                    : 'Order by confirmed arrival.')
                                              : (ar
                                                    ? 'يختار المكتب المريض الحاضر التالي دون تغيير الاستشارات الجارية.'
                                                    : 'Office staff choose the next present patient; active consultations stay unchanged.'),
                                        ),
                                      ],
                                      apply: (cancel, _, _) => gateway.policy(
                                        value,
                                        data.revision,
                                        intent,
                                        cancel,
                                      ),
                                    );
                                  },
                          ),
                        ...live.map((row) => card(row, data, blocked)),
                        if (live.isEmpty)
                          Text(
                            t(
                              'No present patients awaiting care. Absent reservations do not block the queue.',
                              'لا يوجد مرضى حاضرون بانتظار الرعاية. لا تعطل الحجوزات الغائبة الدور.',
                            ),
                          ),
                        if (data.moreQueue)
                          TextButton(
                            onPressed: blocked ? null : () => more('queue'),
                            child: Text(
                              t(
                                'Show more present patients',
                                'عرض مرضى حاضرين إضافيين',
                              ),
                            ),
                          ),
                      ],
                      if (!queueView) ...[
                        OutlinedButton.icon(
                          key: const Key('office-day'),
                          onPressed: busy ? null : chooseDay,
                          icon: const Icon(Icons.calendar_month_outlined),
                          label: Text(
                            '${t("Clinic day", "يوم العيادة")}: $day',
                          ),
                        ),
                        if (operate) ...[
                          TextField(
                            key: const Key('office-lookup-phone'),
                            controller: search,
                            keyboardType: TextInputType.phone,
                            textDirection: TextDirection.ltr,
                            enabled: !blocked,
                            decoration: InputDecoration(
                              labelText: t(
                                'Find patient by phone',
                                'ابحث عن المريض بالهاتف',
                              ),
                            ),
                          ),
                          FilledButton(
                            key: const Key('office-lookup-submit'),
                            onPressed: blocked ? null : lookup,
                            child: Text(t('Find bookings', 'بحث الحجوزات')),
                          ),
                        ],
                        if (operate && data != null)
                          OfficeBookingForm(
                            key: ValueKey('office-form-$day'),
                            ar: ar,
                            data: data,
                            records: [...data.records, ...?found],
                            range: clinicDayWindow(day, widget.clinic.timezone),
                            blocked: blocked,
                            time: time,
                            review: create,
                            moreSlots: () => more('slots'),
                          ),
                        if (data != null)
                          ...records.map((row) => card(row, data, blocked)),
                        if (data != null && records.isEmpty)
                          Text(
                            t(
                              'No matching appointments.',
                              'لا توجد مواعيد مطابقة.',
                            ),
                          ),
                        if (data?.moreAppointments == true)
                          TextButton(
                            onPressed: blocked
                                ? null
                                : () => more('appointments'),
                            child: Text(
                              t('Show more appointments', 'عرض مواعيد إضافية'),
                            ),
                          ),
                        const Divider(),
                        TextButton(
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => NativeReceptionScreen(
                                uid: widget.uid,
                                clinic: widget.clinic,
                                initialDay: day,
                              ),
                            ),
                          ),
                          child: Text(
                            t(
                              'All appointments and video',
                              'كل المواعيد واستشارات الفيديو',
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
