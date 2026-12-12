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
import '../data/availability_providers.dart';
import '../data/clinic_time.dart';

class NativeSlotEditor extends ConsumerWidget {
  const NativeSlotEditor({
    required this.uid,
    required this.clinic,
    required this.accountId,
    super.key,
  });
  final String uid;
  final ClinicMembership clinic;
  final int accountId;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ar = ref.watch(appLanguageProvider) == 'ar',
        identity = ref.watch(authIdentityProvider).asData?.value;
    final allowed =
        identity?.uid == uid &&
        identity?.verified == true &&
        (clinic.isOwner ||
            [
              ClinicMembershipRoleEnum.practitioner,
              ClinicMembershipRoleEnum.dentist,
            ].contains(clinic.role));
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
              constraints: const BoxConstraints(maxWidth: 640),
              child: allowed
                  ? NativeSlotForm(
                      key: ValueKey('$uid:${clinic.clinicId}'),
                      uid: uid,
                      clinic: clinic,
                      accountId: accountId,
                    )
                  : Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        ar
                            ? 'سجّل الدخول مجددًا لإدارة أوقات العيادة.'
                            : 'Sign in again to manage clinic times.',
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class NativeSlotForm extends ConsumerStatefulWidget {
  const NativeSlotForm({
    required this.uid,
    required this.clinic,
    required this.accountId,
    super.key,
  });
  final String uid;
  final ClinicMembership clinic;
  final int accountId;
  @override
  ConsumerState<NativeSlotForm> createState() => _NativeSlotFormState();
}

class _NativeSlotFormState extends ConsumerState<NativeSlotForm> {
  final _form = GlobalKey<FormState>(),
      _name = TextEditingController(),
      _arabicName = TextEditingController();
  late int _practitioner = widget.accountId;
  DateTime? _date;
  TimeOfDay? _time;
  int? _occurrence;
  int _duration = 30;
  SlotCreateKindEnum _kind = SlotCreateKindEnum.clinic;
  bool _consent = false,
      _busy = false,
      _staffBusy = false,
      _staffFailed = false;
  String? _failure, _pendingKey;
  SlotCreate? _pending;
  StaffPage? _staffPage;
  CancelToken? _request, _staffRequest;
  String t(String en, String ar) =>
      ref.read(appLanguageProvider) == 'ar' ? ar : en;
  @override
  void dispose() {
    _request?.cancel();
    _staffRequest?.cancel();
    _name.dispose();
    _arabicName.dispose();
    super.dispose();
  }

  void _edited() {
    setState(() {
      _consent = false;
      _failure = null;
    });
  }

  List<int> _instants() => _date == null || _time == null
      ? const []
      : clinicTimeInstants(
          year: _date!.year,
          month: _date!.month,
          day: _date!.day,
          hour: _time!.hour,
          minute: _time!.minute,
          zone: widget.clinic.timezone,
        );
  Future<void> _pickDate() async {
    try {
      final now = clinicInstant(
            DateTime.now().millisecondsSinceEpoch,
            widget.clinic.timezone,
          ),
          first = DateTime(now.year, now.month, now.day),
          last = DateTime(now.year, now.month, now.day + 90);
      var initial = _date ?? DateTime(now.year, now.month, now.day + 1);
      if (initial.isBefore(first)) initial = first;
      if (initial.isAfter(last)) initial = last;
      final selected = await showDatePicker(
        context: context,
        initialDate: initial,
        firstDate: first,
        lastDate: last,
      );
      if (selected != null && mounted) {
        setState(() {
          _date = selected;
          _occurrence = null;
          _consent = false;
          _failure = null;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _failure = 'time');
    }
  }

  Future<void> _pickTime() async {
    final selected = await showTimePicker(
      context: context,
      initialTime: _time ?? const TimeOfDay(hour: 9, minute: 0),
    );
    if (selected != null && mounted) {
      setState(() {
        _time = selected;
        _occurrence = null;
        _consent = false;
        _failure = null;
      });
    }
  }

  Future<void> _moreStaff(StaffPage? initial) async {
    if (_staffBusy) return;
    setState(() {
      _staffBusy = true;
      _staffFailed = false;
    });
    final cancel = CancelToken();
    _staffRequest = cancel;
    final finish = startNativeLoad(
      ref,
      UsageEventScreenEnum.clinicAvailability,
    );
    try {
      final current = _staffPage ?? initial;
      final result =
          (await ref
                  .read(clinicApiProvider(widget.uid))
                  .getStaffApi()
                  .getStaff(
                    clinicId: widget.clinic.clinicId,
                    after: current?.nextAfter,
                    limit: 25,
                    cancelToken: cancel,
                  ))
              .data;
      if (result == null) throw const FormatException('missing_practitioners');
      finish(UsageEventOutcomeEnum.success);
      if (mounted && !cancel.isCancelled) {
        setState(() {
          final members = List<StaffMember>.of(current?.members ?? []);
          members.addAll(
            result.members.where(
              (member) =>
                  !members.any((item) => item.accountId == member.accountId),
            ),
          );
          _staffPage = StaffPage(members: members, nextAfter: result.nextAfter);
        });
      }
    } catch (error) {
      finish(nativeOutcome(error));
      if (mounted && !cancel.isCancelled) setState(() => _staffFailed = true);
    } finally {
      if (mounted && !cancel.isCancelled) setState(() => _staffBusy = false);
    }
  }

  Future<void> _submit() async {
    if (_busy) return;
    final finish = startNativeAction(
          ref,
          UsageEventScreenEnum.clinicAvailability,
          UsageEventActionEnum.createSlot,
        ),
        instants = _instants();
    final startsAt = instants.length == 1
        ? instants.single
        : instants.contains(_occurrence)
        ? _occurrence
        : null;
    if (!(_form.currentState?.validate() ?? false) ||
        !_consent ||
        startsAt == null) {
      finish(UsageEventOutcomeEnum.validation);
      setState(() => _failure = startsAt == null ? 'time' : 'validation');
      return;
    }
    final now = DateTime.now().millisecondsSinceEpoch;
    if (startsAt < now || startsAt > now + 90 * 86400000) {
      finish(UsageEventOutcomeEnum.validation);
      setState(() => _failure = 'time');
      return;
    }
    final values = {
      'practitionerId': _practitioner,
      'publicName': _name.text.trim(),
      'publicNameAr': _arabicName.text.trim(),
      'startsAt': startsAt,
      'durationMinutes': _duration,
      'kind': _kind.value,
      'confirmPublic': true,
    };
    final key = jsonEncode(values);
    if (_pending == null || _pendingKey != key) {
      final random = Random.secure();
      _pending = SlotCreate.fromJson({
        ...values,
        'requestId': base64UrlEncode(
          List.generate(24, (_) => random.nextInt(256)),
        ),
      });
      _pendingKey = key;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _busy = true;
      _failure = null;
    });
    final cancel = CancelToken();
    _request = cancel;
    try {
      final result =
          (await ref
                  .read(clinicApiProvider(widget.uid))
                  .getAvailabilityApi()
                  .createSlot(
                    clinicId: widget.clinic.clinicId,
                    slotCreate: _pending!,
                    cancelToken: cancel,
                  ))
              .data;
      if (result == null) throw const FormatException('missing_availability');
      if (!mounted || cancel.isCancelled) {
        finish(UsageEventOutcomeEnum.cancelled);
        return;
      }
      finish(UsageEventOutcomeEnum.success);
      Navigator.of(context).pop(result);
    } catch (error) {
      final outcome = nativeOutcome(error);
      finish(outcome);
      if (mounted && !cancel.isCancelled) {
        setState(
          () => _failure = outcome == UsageEventOutcomeEnum.conflict
              ? 'conflict'
              : 'save',
        );
      }
    } finally {
      if (mounted && !cancel.isCancelled) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(appLanguageProvider);
    ref.watch(clinicApiProvider(widget.uid));
    final initialStaff = widget.clinic.isOwner
        ? ref.watch(
            availabilityPractitionersProvider(
              widget.uid,
              widget.clinic.clinicId,
            ),
          )
        : null;
    final staff = _staffPage ?? initialStaff?.asData?.value,
        doctors = (staff?.members ?? <StaffMember>[])
            .where(
              (member) => [
                StaffMemberRoleEnum.practitioner,
                StaffMemberRoleEnum.dentist,
              ].contains(member.role),
            )
            .toList();
    final instants = _instants(),
        localizations = MaterialLocalizations.of(context);
    final feedback = switch (_failure) {
      'validation' => t(
        'Check the appointment details and approve the public information.',
        'راجع تفاصيل الموعد ووافق على المعلومات العامة.',
      ),
      'time' => t(
        'Choose a valid clinic date/time and an occurrence if the clock time repeats.',
        'اختر تاريخًا ووقتًا صالحين في العيادة وحدد فرق التوقيت إذا تكرر الوقت.',
      ),
      'conflict' => t(
        'This time is no longer available. Choose another time.',
        'هذا الوقت لم يعد متاحًا. اختر وقتًا آخر.',
      ),
      'save' => t(
        'This change could not be saved. Your details are kept for another try.',
        'تعذر حفظ التغيير. احتفظنا بالبيانات للمحاولة مجددًا.',
      ),
      _ => null,
    };
    return Form(
      key: _form,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
        children: [
          Text(
            t('Add an appointment time', 'إضافة وقت موعد'),
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 12),
          Text(
            t(
              'Times use the clinic time zone',
              'تُعرض الأوقات بالمنطقة الزمنية للعيادة',
            ),
          ),
          Text(widget.clinic.timezone, textDirection: TextDirection.ltr),
          const SizedBox(height: 20),
          if (widget.clinic.isOwner) ...[
            DropdownButtonFormField<int>(
              key: const ValueKey('slot-practitioner'),
              initialValue: _practitioner,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: t('Practitioner', 'الممارس الصحي'),
              ),
              items: [
                DropdownMenuItem(
                  value: widget.accountId,
                  child: Text(t('My availability', 'مواعيدي المتاحة')),
                ),
                for (final member in doctors.where(
                  (member) => member.accountId != widget.accountId,
                ))
                  DropdownMenuItem(
                    value: member.accountId,
                    child: Text(
                      member.name.isNotEmpty ? member.name : member.email,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                if (_practitioner != widget.accountId &&
                    !doctors.any((member) => member.accountId == _practitioner))
                  DropdownMenuItem(
                    value: _practitioner,
                    child: Text(t('Selected practitioner', 'الممارس المحدد')),
                  ),
              ],
              onChanged: _busy
                  ? null
                  : (value) {
                      if (value != null) {
                        _practitioner = value;
                        _edited();
                      }
                    },
            ),
            if (initialStaff?.hasError == true || _staffFailed)
              Text(
                t(
                  'Practitioner choices could not be loaded.',
                  'تعذر تحميل خيارات الممارسين.',
                ),
              ),
            if (_staffBusy) const LinearProgressIndicator(),
            if (staff?.nextAfter != null)
              TextButton(
                onPressed: _busy || _staffBusy
                    ? null
                    : () => _moreStaff(initialStaff?.asData?.value),
                child: Text(
                  t('Load more practitioners', 'تحميل المزيد من الممارسين'),
                ),
              ),
            if (initialStaff?.hasError == true)
              TextButton(
                onPressed: () => ref.invalidate(
                  availabilityPractitionersProvider(
                    widget.uid,
                    widget.clinic.clinicId,
                  ),
                ),
                child: Text(t('Try again', 'حاول مجددًا')),
              ),
            const SizedBox(height: 16),
          ],
          TextFormField(
            key: const ValueKey('slot-public-name'),
            controller: _name,
            enabled: !_busy,
            maxLength: 100,
            decoration: InputDecoration(
              labelText: t(
                'Public practitioner name',
                'اسم الممارس الظاهر للعامة',
              ),
            ),
            onChanged: (_) => _edited(),
            validator: (value) =>
                (value?.trim().runes.length ?? 0) < 2 ||
                    (value?.trim().runes.length ?? 0) > 100
                ? t('Enter a public name.', 'أدخل اسمًا للعامة.')
                : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            key: const ValueKey('slot-public-name-ar'),
            controller: _arabicName,
            validator: (value) => (value?.trim().runes.length ?? 0) > 100
                ? t('Use at most 100 characters.', 'استخدم ١٠٠ حرف كحد أقصى.')
                : null,
            enabled: !_busy,
            maxLength: 100,
            decoration: InputDecoration(
              labelText: t(
                'Public practitioner name in Arabic (optional)',
                'اسم الممارس بالعربية (اختياري)',
              ),
            ),
            onChanged: (_) => _edited(),
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            key: const ValueKey('slot-date'),
            onPressed: _busy ? null : _pickDate,
            icon: const Icon(Icons.calendar_today_outlined),
            label: Text(
              _date == null
                  ? t('Choose date', 'اختيار التاريخ')
                  : localizations.formatShortDate(_date!),
            ),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            key: const ValueKey('slot-time'),
            onPressed: _busy ? null : _pickTime,
            icon: const Icon(Icons.schedule),
            label: Text(
              _time == null
                  ? t('Choose time', 'اختيار الوقت')
                  : localizations.formatTimeOfDay(_time!),
            ),
          ),
          if (instants.length > 1) ...[
            const SizedBox(height: 16),
            Text(
              t(
                'This clock time occurs twice. Choose its UTC offset.',
                'يتكرر هذا الوقت مرتين. اختر فرق التوقيت عن UTC.',
              ),
            ),
            DropdownButtonFormField<int>(
              key: ValueKey('slot-occurrence:${instants.join(',')}'),
              initialValue: _occurrence,
              isExpanded: true,
              items: [
                for (final stamp in instants)
                  DropdownMenuItem(
                    value: stamp,
                    child: Text(
                      clinicOffset(stamp, widget.clinic.timezone),
                      textDirection: TextDirection.ltr,
                    ),
                  ),
              ],
              onChanged: _busy
                  ? null
                  : (value) {
                      _occurrence = value;
                      _edited();
                    },
              decoration: InputDecoration(
                labelText: t('Choose an occurrence', 'اختر التوقيت'),
              ),
            ),
          ],
          const SizedBox(height: 16),
          DropdownButtonFormField<int>(
            initialValue: _duration,
            isExpanded: true,
            decoration: InputDecoration(
              labelText: t('Duration in minutes', 'المدة بالدقائق'),
            ),
            items: [
              for (var value = 5; value <= 180; value += 5)
                DropdownMenuItem(
                  value: value,
                  child: Text(localizations.formatDecimal(value)),
                ),
            ],
            onChanged: _busy
                ? null
                : (value) {
                    if (value != null) {
                      _duration = value;
                      _edited();
                    }
                  },
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<SlotCreateKindEnum>(
            initialValue: _kind,
            isExpanded: true,
            decoration: InputDecoration(
              labelText: t('Appointment type', 'نوع الموعد'),
            ),
            items: [
              DropdownMenuItem(
                value: SlotCreateKindEnum.clinic,
                child: Text(t('At the clinic', 'في العيادة')),
              ),
              DropdownMenuItem(
                value: SlotCreateKindEnum.video,
                child: Text(t('Video call', 'مكالمة فيديو')),
              ),
            ],
            onChanged: _busy
                ? null
                : (value) {
                    if (value != null) {
                      _kind = value;
                      _edited();
                    }
                  },
          ),
          const SizedBox(height: 16),
          CheckboxListTile(
            key: const ValueKey('slot-consent'),
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: _consent,
            onChanged: _busy
                ? null
                : (value) => setState(() => _consent = value ?? false),
            title: Text(
              t(
                'I approve showing these practitioner details and this available time when my clinic is publicly listed.',
                'أوافق على إظهار بيانات الممارس ووقت الموعد عند نشر عيادتي في الدليل العام.',
              ),
            ),
          ),
          if (feedback != null)
            Semantics(
              liveRegion: true,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(feedback),
              ),
            ),
          FilledButton(
            key: const ValueKey('slot-submit'),
            onPressed: _busy ? null : _submit,
            child: Text(
              _busy
                  ? t('Saving…', 'جارٍ الحفظ…')
                  : t('Add time', 'إضافة الوقت'),
            ),
          ),
        ],
      ),
    );
  }
}
