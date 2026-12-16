import 'package:flutter/material.dart';
import '../data/ai_gateway.dart';

class NativeAiScheduleProposal extends StatefulWidget {
  const NativeAiScheduleProposal({
    super.key,
    required this.view,
    required this.ar,
    required this.onReject,
    required this.onAccept,
  });
  final AiScheduleSelection view;
  final bool ar;
  final VoidCallback onReject;
  final void Function(int, String)? onAccept;
  @override
  State<NativeAiScheduleProposal> createState() => _ScheduleState();
}

class _ScheduleState extends State<NativeAiScheduleProposal> {
  late DateTime day = DateTime.parse(widget.view.day);
  bool consumed = false;
  String t(String en, String ar) => widget.ar ? ar : en;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            t('Review clinic schedule', 'راجع جدول العيادة'),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Text(MaterialLocalizations.of(context).formatFullDate(day)),
          Text(
            t(
              'Schedule records are loaded only after you accept, using your clinic permissions.',
              'تُحمّل سجلات الجدول بعد القبول فقط، وفق صلاحياتك في العيادة.',
            ),
          ),
          TextButton(
            onPressed: consumed
                ? null
                : () async {
                    final next = await showDatePicker(
                      context: context,
                      initialDate: day,
                      firstDate: DateTime(1970, 1, 2),
                      lastDate: DateTime(2100, 12, 31),
                    );
                    if (next != null && mounted) setState(() => day = next);
                  },
            child: Text(t('Change day', 'تغيير اليوم')),
          ),
          FilledButton(
            key: const Key('ai-accept-schedule'),
            onPressed: consumed || widget.onAccept == null
                ? null
                : () {
                    setState(() => consumed = true);
                    widget.onAccept!(
                      widget.view.clinicId,
                      '${day.year.toString().padLeft(4, '0')}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}',
                    );
                  },
            child: Text(t('Accept suggestion', 'قبول الاقتراح')),
          ),
          OutlinedButton(
            onPressed: consumed ? null : widget.onReject,
            child: Text(t('Reject suggestion', 'رفض الاقتراح')),
          ),
        ],
      ),
    ),
  );
}
