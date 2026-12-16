import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/i18n/app_language.dart';
import '../data/clinic_campaign_link.dart';
import 'native_directory_screen.dart';

/// Both cold and warm links open the maintained public clinic screen. That
/// screen re-fetches current publication state; no booking/auth action runs here.
Route<void>? clinicCampaignRoute(String? raw) {
  final target = raw == null ? null : ClinicCampaignTarget.tryParse(raw);
  if (target == null) return null;
  return MaterialPageRoute<void>(
    // Keep public slugs/URLs out of analytics route names and arguments.
    settings: const RouteSettings(name: 'clinic'),
    builder: (_) => NativeClinicCampaignEntry(target: target),
  );
}

List<Route<dynamic>> initialClinicCampaignRoutes(
  String initialRoute,
  WidgetBuilder home,
) {
  final campaign = clinicCampaignRoute(initialRoute);
  return [
    MaterialPageRoute<void>(
      settings: const RouteSettings(name: '/'),
      builder: home,
    ),
    ?campaign,
  ];
}

class NativeClinicCampaignEntry extends ConsumerStatefulWidget {
  const NativeClinicCampaignEntry({super.key, required this.target});
  final ClinicCampaignTarget target;
  @override
  ConsumerState<NativeClinicCampaignEntry> createState() => _EntryState();
}

class _EntryState extends ConsumerState<NativeClinicCampaignEntry> {
  bool ready = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(appLanguageProvider.notifier).select(widget.target.language);
      setState(() => ready = true);
    });
  }

  @override
  Widget build(BuildContext context) => ready
      ? NativePublicClinicScreen(slug: widget.target.slug)
      : const Scaffold(body: Center(child: CircularProgressIndicator()));
}
