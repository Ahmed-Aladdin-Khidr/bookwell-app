import 'dart:convert';
import 'dart:math';
import 'package:bookwell_sdk/bookwell_sdk.dart';
import 'package:flutter/material.dart';
import '../../patient_contact/domain/patient_contact.dart';
import '../../reception/data/clinic_day.dart';
import '../domain/office_models.dart';

String newOfficeIntent() =>
    base64UrlEncode(List.generate(24, (_) => Random.secure().nextInt(256)));

class OfficeBookingForm extends StatefulWidget {
  const OfficeBookingForm({
    super.key,
    required this.ar,
    required this.data,
    required this.records,
    required this.range,
    required this.blocked,
    required this.time,
    required this.review,
    required this.moreSlots,
  });
  final bool ar, blocked;
  final OfficeDeskData data;
  final List<DeskRecord> records;
  final ClinicDayWindow range;
  final String Function(int) time;
  final Future<bool> Function(OfficeDraft) review;
  final VoidCallback moreSlots;
  @override
  State<OfficeBookingForm> createState() => _BookingState();
}

class _BookingState extends State<OfficeBookingForm> {
  final name = TextEditingController(), phone = TextEditingController();
  String? slot, error;
  bool confirm = true, present = false, busy = false;
  OfficeDraft? pending;
  String t(String en, String ar) => widget.ar ? ar : en;
  @override
  void dispose() {
    name.dispose();
    phone.dispose();
    super.dispose();
  }

  Map<
    String,
    ({int stamp, String clinician, DeskRecord? previous, bool unavailable})
  >
  get choices {
    final result =
        <
          String,
          ({
            int stamp,
            String clinician,
            DeskRecord? previous,
            bool unavailable,
          })
        >{};
    for (final item in widget.data.slots) {
      if (item.kind == ManagedSlotKindEnum.clinic &&
          item.status != ManagedSlotStatusEnum.cancelled &&
          item.startsAt >= widget.range.from &&
          item.startsAt < widget.range.until) {
        result[item.id] = (
          stamp: item.startsAt,
          clinician: widget.ar && item.publicNameAr.isNotEmpty
              ? item.publicNameAr
              : item.publicName,
          previous: null,
          unavailable: item.status != ManagedSlotStatusEnum.open,
        );
      }
    }
    for (final row in widget.records) {
      if (['scheduled', 'checked_in', 'in_consultation'].contains(row.status) &&
          row.startsAt >= widget.range.from &&
          row.startsAt < widget.range.until) {
        result[row.slotId] = (
          stamp: row.startsAt,
          clinician: widget.ar && row.clinicianAr.isNotEmpty
              ? row.clinicianAr
              : row.clinician,
          previous: row,
          unavailable: row.status != 'scheduled' || row.arrived != null,
        );
      }
    }
    return result;
  }

  void invalidate() {
    pending = null;
    error = null;
  }

  Future<void> prepare() async {
    if (busy || widget.blocked) return;
    final contact = patientContact(name: name.text, phone: phone.text),
        choice = choices[slot];
    if (contact.contact == null || choice == null || choice.unavailable) {
      setState(
        () => error = t(
          'Enter name and phone with country code, then choose an available clinic time.',
          'أدخل الاسم والهاتف برمز الدولة، ثم اختر وقتًا متاحًا في العيادة.',
        ),
      );
      return;
    }
    final draft =
        pending ??
        OfficeDraft(
          slotId: slot!,
          contact: contact.contact!,
          confirmBooking: confirm,
          present: present,
          requestId: newOfficeIntent(),
          previous: choice.previous,
        );
    pending = draft;
    setState(() => busy = true);
    final saved = await widget.review(draft);
    if (!mounted) return;
    setState(() {
      busy = false;
      if (saved) {
        name.clear();
        phone.clear();
        slot = null;
        present = false;
        pending = null;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final values = choices.entries.toList()
          ..sort((a, b) => a.value.stamp.compareTo(b.value.stamp)),
        blocked = widget.blocked || busy;
    return ExpansionTile(
      key: const Key('office-add-appointment'),
      tilePadding: EdgeInsets.zero,
      title: Text(
        t('Add an appointment or walk-in', 'إضافة موعد أو مريض حضر مباشرة'),
      ),
      children: [
        TextField(
          key: const Key('office-name'),
          controller: name,
          maxLength: 100,
          enabled: !blocked,
          onChanged: (_) => invalidate(),
          decoration: InputDecoration(
            labelText: t('Patient name (required)', 'اسم المريض (مطلوب)'),
          ),
        ),
        TextField(
          key: const Key('office-phone'),
          controller: phone,
          enabled: !blocked,
          keyboardType: TextInputType.phone,
          textDirection: TextDirection.ltr,
          onChanged: (_) => invalidate(),
          decoration: InputDecoration(
            labelText: t(
              'Phone with country code (required)',
              'الهاتف برمز الدولة (مطلوب)',
            ),
            hintText: '+12025550100',
          ),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          key: ValueKey(
            'office-slot:${slot ?? ""}:${values.map((e) => e.key).join()}',
          ),
          isExpanded: true,
          initialValue: choices.containsKey(slot) ? slot : null,
          decoration: InputDecoration(
            labelText: t('Clinic time', 'وقت العيادة'),
          ),
          items: values
              .map(
                (entry) => DropdownMenuItem(
                  value: entry.key,
                  enabled: !entry.value.unavailable,
                  child: Text(
                    '${widget.time(entry.value.stamp)} · ${entry.value.clinician}${entry.value.previous == null ? "" : " · ${t("Review replacement", "مراجعة الاستبدال")}"}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              )
              .toList(),
          onChanged: blocked
              ? null
              : (value) => setState(() {
                  slot = value;
                  invalidate();
                }),
        ),
        if (values.isEmpty)
          Text(
            t(
              'Ask the clinic owner to add available times, or search the booked patient by phone.',
              'اطلب من مالك العيادة إضافة أوقات متاحة، أو ابحث عن المريض صاحب الحجز بالهاتف.',
            ),
          ),
        if (widget.data.moreSlots)
          TextButton(
            onPressed: blocked ? null : widget.moreSlots,
            child: Text(t('Show more clinic times', 'عرض أوقات إضافية')),
          ),
        CheckboxListTile(
          key: const Key('office-confirm-booking'),
          contentPadding: EdgeInsets.zero,
          value: confirm,
          onChanged: blocked
              ? null
              : (value) => setState(() {
                  confirm = value == true;
                  invalidate();
                }),
          title: Text(t('Confirm booking now', 'تأكيد الحجز الآن')),
        ),
        CheckboxListTile(
          key: const Key('office-present'),
          contentPadding: EdgeInsets.zero,
          value: present,
          onChanged: blocked
              ? null
              : (value) => setState(() {
                  present = value == true;
                  invalidate();
                }),
          title: Text(
            t(
              'Patient is physically here (walk-in)',
              'المريض حاضر فعليًا (حضور مباشر)',
            ),
          ),
        ),
        Text(
          t(
            'Contact stays within this clinic. No SMS verification in early access.',
            'تبقى بيانات الاتصال ضمن هذه العيادة. لا تحقق برسالة نصية في الوصول المبكر.',
          ),
        ),
        if (error != null)
          Text(
            error!,
            key: const Key('office-booking-error'),
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        const SizedBox(height: 12),
        FilledButton(
          key: const Key('office-review-booking'),
          onPressed: blocked ? null : prepare,
          child: Text(t('Review appointment', 'مراجعة الموعد')),
        ),
      ],
    );
  }
}
