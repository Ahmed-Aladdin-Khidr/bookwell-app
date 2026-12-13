import 'package:flutter/material.dart';
import '../../../core/analytics/usage_preferences_sheet.dart';
import '../../../core/branding/bookwell_brand.dart';

class NotificationScaffold extends StatelessWidget {
  const NotificationScaffold({
    required this.ar,
    required this.child,
    super.key,
  });
  final bool ar;
  final Widget child;
  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
    child: Scaffold(
      appBar: AppBar(
        title: const BookwellBrand(),
        actions: const [UsageLanguageAction(), UsagePrivacyAction()],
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

String notificationTime(BuildContext context, int stamp) {
  final date = DateTime.fromMillisecondsSinceEpoch(stamp),
      locale = MaterialLocalizations.of(context);
  return '${locale.formatMediumDate(date)} · ${locale.formatTimeOfDay(TimeOfDay.fromDateTime(date))}';
}
