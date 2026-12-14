import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/i18n/app_language.dart';
import '../data/push_providers.dart';

class NativePushPreferences extends ConsumerStatefulWidget {
  const NativePushPreferences({required this.uid, super.key});
  final String uid;
  @override
  ConsumerState<NativePushPreferences> createState() => _PushPreferencesState();
}

class _PushPreferencesState extends ConsumerState<NativePushPreferences> {
  bool _opened = false, _busy = false, _enabled = false;
  String? _notice;
  String t(String en, String ar) =>
      ref.read(appLanguageProvider) == 'ar' ? ar : en;
  Future<void> _run(String action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _notice = null;
    });
    final controller = ref.read(nativePushControllerProvider),
        api = ref.read(nativePushBackendProvider(widget.uid));
    try {
      switch (action) {
        case 'enable':
          await controller.enable(
            widget.uid,
            api,
            ref.read(appLanguageProvider),
          );
        case 'disable':
          await controller.disable(widget.uid, api);
        case 'test':
          await controller.test(widget.uid, api);
      }
      final enabled = await controller.status(widget.uid, api);
      if (mounted) {
        setState(() {
          _enabled = enabled;
          if (action == 'test') {
            _notice = t(
              'Test requested. Delivery depends on your device and connection.',
              'تم طلب الاختبار. يعتمد وصوله على جهازك والاتصال.',
            );
          }
        });
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _notice = t(
            'Push is unavailable or permission was not granted. Your in-app inbox still works.',
            'الإشعارات غير متاحة أو لم يُمنح الإذن. يظل صندوق الإشعارات داخل التطبيق متاحًا.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(appLanguageProvider);
    return ExpansionTile(
      title: Text(t('Device notifications', 'إشعارات الجهاز')),
      onExpansionChanged: (open) {
        if (open && !_opened) {
          _opened = true;
          _run('status');
        }
      },
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                t(
                  'Optional generic alerts on Android. No patient details appear in notifications.',
                  'تنبيهات عامة اختيارية على أندرويد. لا تظهر بيانات المرضى في الإشعارات.',
                ),
              ),
              const SizedBox(height: 8),
              if (_notice != null)
                Semantics(liveRegion: true, child: Text(_notice!)),
              if (_busy) const LinearProgressIndicator(),
              if (!_enabled)
                FilledButton(
                  onPressed: _busy ? null : () => _run('enable'),
                  child: Text(t('Enable notifications', 'تفعيل الإشعارات')),
                ),
              if (_enabled) ...[
                OutlinedButton(
                  onPressed: _busy ? null : () => _run('disable'),
                  child: Text(
                    t(
                      'Turn off on this device',
                      'إيقاف الإشعارات على هذا الجهاز',
                    ),
                  ),
                ),
                TextButton(
                  onPressed: _busy ? null : () => _run('test'),
                  child: Text(t('Send a test', 'إرسال اختبار')),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
