import 'package:bookwell_sdk/bookwell_sdk.dart';
import 'package:flutter/material.dart';
import '../data/clinic_time.dart';

PublicSlot publicSlotFromManaged(ManagedSlot slot) => PublicSlot(
  id: slot.id,
  publicName: slot.publicName,
  publicNameAr: slot.publicNameAr,
  startsAt: slot.startsAt,
  endsAt: slot.endsAt,
  kind: slot.kind == ManagedSlotKindEnum.clinic
      ? PublicSlotKindEnum.clinic
      : PublicSlotKindEnum.video,
);

class NativeSlotCard extends StatelessWidget {
  const NativeSlotCard({
    required this.slot,
    required this.zone,
    required this.arabic,
    this.status,
    this.withdraw,
    this.book,
    this.busy = false,
    super.key,
  });
  final PublicSlot slot;
  final String zone;
  final bool arabic, busy;
  final ManagedSlotStatusEnum? status;
  final VoidCallback? withdraw, book;
  @override
  Widget build(BuildContext context) {
    String t(String en, String ar) => arabic ? ar : en;
    final localizations = MaterialLocalizations.of(context);
    Widget instant(int stamp) {
      try {
        final local = clinicInstant(stamp, zone);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${localizations.formatShortDate(local)} · ${localizations.formatTimeOfDay(TimeOfDay(hour: local.hour, minute: local.minute))}',
            ),
            Text(
              clinicOffset(stamp, zone),
              textDirection: TextDirection.ltr,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        );
      } catch (_) {
        return Text(
          '${DateTime.fromMillisecondsSinceEpoch(stamp, isUtc: true).toIso8601String()} UTC',
          textDirection: TextDirection.ltr,
        );
      }
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              arabic && slot.publicNameAr.isNotEmpty
                  ? slot.publicNameAr
                  : slot.publicName,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text(
              slot.kind == PublicSlotKindEnum.clinic
                  ? t('At the clinic', 'في العيادة')
                  : t('Video call', 'مكالمة فيديو'),
            ),
            const SizedBox(height: 12),
            instant(slot.startsAt),
            const SizedBox(height: 8),
            instant(slot.endsAt),
            if (status != null) ...[
              const SizedBox(height: 12),
              Text(switch (status!) {
                ManagedSlotStatusEnum.open => t('Available', 'متاح'),
                ManagedSlotStatusEnum.booked => t('Booked', 'محجوز'),
                ManagedSlotStatusEnum.cancelled => t('Withdrawn', 'مسحوب'),
              }),
            ],
            if (book != null)
              FilledButton(
                onPressed: busy ? null : book,
                child: Text(t("Choose this time", "اختيار هذا الموعد")),
              ),
            if (withdraw != null)
              TextButton(
                onPressed: busy ? null : withdraw,
                child: Text(t('Withdraw time', 'سحب الوقت')),
              ),
          ],
        ),
      ),
    );
  }
}
