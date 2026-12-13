import 'package:bookwell_sdk/bookwell_sdk.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../i18n/app_language.dart';
import 'native_usage_provider.dart';

class UsagePrivacyAction extends ConsumerWidget {
  const UsagePrivacyAction({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ar = ref.watch(appLanguageProvider) == 'ar';
    return IconButton(
      tooltip: ar ? 'خصوصية الاستخدام' : 'Usage privacy',
      icon: const Icon(Icons.privacy_tip_outlined),
      onPressed: () => showModalBottomSheet<void>(
        context: context,
        useSafeArea: true,
        isScrollControlled: true,
        routeSettings: const RouteSettings(name: 'usage_privacy'),
        builder: (_) => const UsagePreferencesSheet(),
      ),
    );
  }
}

class UsagePreferencesSheet extends ConsumerStatefulWidget {
  const UsagePreferencesSheet({super.key});
  @override
  ConsumerState<UsagePreferencesSheet> createState() =>
      _UsagePreferencesSheetState();
}

class _UsagePreferencesSheetState extends ConsumerState<UsagePreferencesSheet> {
  bool _busy = false, _failed = false;
  @override
  Widget build(BuildContext context) {
    final ar = ref.watch(appLanguageProvider) == 'ar';
    String t(String en, String arabic) => ar ? arabic : en;
    return Directionality(
      textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                t('Usage privacy', 'خصوصية الاستخدام'),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              Text(
                t(
                  'Usage statistics are optional and off until you agree. Change your choice here without affecting your account or bookings. We measure screens and actions, excluding form details and clinic information.',
                  'إحصاءات الاستخدام اختيارية ومتوقفة حتى توافق. يمكنك تغيير اختيارك هنا دون التأثير على الحساب أو الحجوزات. نقيس الشاشات والإجراءات فقط، دون تفاصيل النماذج أو العيادة.',
                ),
              ),
              const SizedBox(height: 16),
              ref
                  .watch(nativeUsageProvider)
                  .when(
                    loading: () =>
                        const Center(child: CircularProgressIndicator()),
                    error: (_, _) => Text(
                      t(
                        'Usage statistics are off.',
                        'إحصاءات الاستخدام متوقفة.',
                      ),
                    ),
                    data: (service) => SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        t('Share usage statistics', 'مشاركة إحصاءات الاستخدام'),
                      ),
                      value: service.enabled,
                      onChanged: _busy
                          ? null
                          : (value) async {
                              setState(() {
                                _busy = true;
                                _failed = false;
                              });
                              final saved = await service.setEnabled(value);
                              if (mounted) {
                                setState(() {
                                  _busy = false;
                                  _failed = !saved;
                                });
                              }
                            },
                    ),
                  ),
              if (_failed)
                Text(
                  t(
                    'This preference could not be saved. Tracking is off.',
                    'تعذر حفظ التفضيل. التتبع متوقف.',
                  ),
                ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => Navigator.pop(context),
                child: Text(t('Done', 'تم')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class UsageLanguageAction extends ConsumerWidget {
  const UsageLanguageAction({this.enabled = true, super.key});
  final bool enabled;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ar = ref.watch(appLanguageProvider) == 'ar';
    final compact = MediaQuery.sizeOf(context).width < 360;
    final button = TextButton(
      onPressed: !enabled
          ? null
          : () {
              final finish = ref
                  .read(nativeUsageProvider)
                  .asData
                  ?.value
                  .start(
                    UsageEventScreenEnum.app,
                    UsageEventActionEnum.switchLanguage,
                  );
              ref.read(appLanguageProvider.notifier).toggle();
              finish?.call(UsageEventOutcomeEnum.success);
            },
      child: compact
          ? const Icon(Icons.translate)
          : Text(ar ? 'English' : 'العربية'),
    );
    return Tooltip(message: ar ? 'English' : 'العربية', child: button);
  }
}
