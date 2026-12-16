import 'package:bookwell_sdk/bookwell_sdk.dart';
import 'package:flutter/material.dart';
import '../../availability/presentation/slot_card.dart';
import '../../availability/data/clinic_time.dart';
import '../data/ai_gateway.dart';

/// An editable local draft. Selection has no gateway/navigation effects;
/// explicit acceptance hands off to the authenticated, editable review flow.
class NativeAiProposalCard extends StatefulWidget {
  const NativeAiProposalCard({
    super.key,
    required this.view,
    required this.ar,
    required this.busy,
    required this.onReject,
    required this.onClinic,
    required this.onBooking,
  });
  final AiPresentation view;
  final bool ar, busy;
  final VoidCallback onReject;
  final Future<void> Function(String) onClinic;
  final void Function(String, String) onBooking;
  @override
  State<NativeAiProposalCard> createState() => _ProposalState();
}

class _ProposalState extends State<NativeAiProposalCard> {
  String? selected;
  bool consumed = false;
  String t(String en, String ar) => widget.ar ? ar : en;
  @override
  void initState() {
    super.initState();
    selected = switch (widget.view) {
      AiClinicChoices(:final page) => page.clinics.firstOrNull?.slug,
      AiSlotChoices(:final page) => page.slots.firstOrNull?.id,
      AiBookingSelection(:final slotId) => slotId,
      _ => null,
    };
  }

  List<PublicSlot> get slots => switch (widget.view) {
    AiSlotChoices(:final page) => page.slots,
    AiBookingSelection(:final slots) => slots,
    _ => const [],
  };
  bool get valid => switch (widget.view) {
    AiClinicChoices(:final page) =>
      page.clinics.where((c) => c.slug == selected).length == 1,
    _ => slots.where((s) => s.id == selected).length == 1,
  };
  Future<void> accept() async {
    if (consumed || widget.busy || !valid) return;
    setState(() => consumed = true);
    switch (widget.view) {
      case AiClinicChoices():
        await widget.onClinic(selected!);
      case AiSlotChoices(:final slug):
        widget.onBooking(slug, selected!);
      case AiBookingSelection(:final slug):
        widget.onBooking(slug, selected!);
      default:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final blocked = consumed || widget.busy;
    final view = widget.view;
    final currentSlot = slots.where((slot) => slot.id == selected).firstOrNull;
    final zone = switch (view) {
      AiSlotChoices(:final timezone) => timezone,
      AiBookingSelection(:final timezone) => timezone,
      _ => 'UTC',
    };
    String slotLabel(PublicSlot slot) {
      final local = clinicInstant(slot.startsAt, zone);
      final l = MaterialLocalizations.of(context);
      return '${l.formatShortDate(local)} · ${l.formatTimeOfDay(TimeOfDay(hour: local.hour, minute: local.minute))}';
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: RadioGroup<String>(
          groupValue: selected,
          onChanged: (value) {
            if (!blocked) setState(() => selected = value);
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                t('AI suggestion', 'اقتراح الذكاء الاصطناعي'),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              Text(
                t(
                  'Edit the selection, then accept or reject. Accepting opens the next review step; it does not confirm a booking.',
                  'عدّل الاختيار، ثم اقبل الاقتراح أو ارفضه. القبول يفتح خطوة المراجعة التالية ولا يؤكد الحجز.',
                ),
              ),
              const SizedBox(height: 12),
              if (view case AiClinicChoices(:final page)) ...[
                for (final clinic in page.clinics)
                  RadioListTile<String>(
                    key: ValueKey('ai-clinic-option-${clinic.slug}'),
                    value: clinic.slug,
                    enabled: !blocked,
                    title: Text(
                      widget.ar && clinic.nameAr.isNotEmpty
                          ? clinic.nameAr
                          : clinic.name,
                    ),
                    subtitle: Text(
                      widget.ar && clinic.specialtyAr.isNotEmpty
                          ? clinic.specialtyAr
                          : clinic.specialty,
                    ),
                  ),
                if (page.clinics.isEmpty)
                  Text(
                    t('No clinics were found.', 'لم يتم العثور على عيادات.'),
                  ),
              ] else ...[
                if (view case AiBookingSelection(
                  :final clinicName,
                  :final clinicNameAr,
                ))
                  Text(
                    widget.ar && clinicNameAr.isNotEmpty
                        ? clinicNameAr
                        : clinicName,
                  ),
                if (currentSlot != null)
                  NativeSlotCard(
                    slot: currentSlot,
                    zone: zone,
                    arabic: widget.ar,
                    busy: blocked,
                  ),
                if (slots.length > 1 ||
                    (currentSlot == null && slots.isNotEmpty))
                  ExpansionTile(
                    key: const Key('ai-edit-times'),
                    title: Text(t('Change time', 'تغيير الموعد')),
                    children: [
                      for (final slot in slots)
                        RadioListTile<String>(
                          key: ValueKey('ai-slot-option-${slot.id}'),
                          value: slot.id,
                          enabled: !blocked,
                          title: Text(slotLabel(slot)),
                          subtitle: Text(
                            widget.ar && slot.publicNameAr.isNotEmpty
                                ? slot.publicNameAr
                                : slot.publicName,
                          ),
                        ),
                    ],
                  ),
                if (slots.isEmpty)
                  Text(
                    t('No available times were found.', 'لا توجد أوقات متاحة.'),
                  ),
              ],
              const SizedBox(height: 12),
              FilledButton(
                key: const Key('ai-accept-suggestion'),
                onPressed: blocked || !valid ? null : accept,
                child: Text(t('Accept suggestion', 'قبول الاقتراح')),
              ),
              OutlinedButton(
                key: const Key('ai-reject-suggestion'),
                onPressed: blocked
                    ? null
                    : () {
                        if (consumed) return;
                        setState(() => consumed = true);
                        widget.onReject();
                      },
                child: Text(t('Reject suggestion', 'رفض الاقتراح')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
