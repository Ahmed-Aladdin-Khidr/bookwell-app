import 'package:bookwell_sdk/bookwell_sdk.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/analytics/native_usage.dart';
import '../../../core/analytics/native_usage_provider.dart';
import '../../../core/i18n/app_language.dart';

const workspaceGuidePreference = 'bookwell.workspaceGuide.v1';
const guideTargets = ['clinics', 'appointments', 'notifications', 'account'];

class NativeGuideHost extends ConsumerStatefulWidget {
  const NativeGuideHost({required this.uid, required this.child, super.key});
  final String? uid;
  final Widget child;
  @override
  ConsumerState<NativeGuideHost> createState() => _NativeGuideHostState();
}

class _NativeGuideHostState extends ConsumerState<NativeGuideHost> {
  int? _step;
  int _epoch = 0;
  NativeUsage? _usage;
  final _targets = <String, BuildContext>{};
  final _focus = FocusNode(), _replayFocus = FocusNode();
  @override
  void initState() {
    super.initState();
    _initialize();
  }

  @override
  void didUpdateWidget(NativeGuideHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.uid != oldWidget.uid) {
      _epoch++;
      _step = null;
      _initialize();
    }
  }

  Future<void> _initialize() async {
    final epoch = _epoch;
    if (widget.uid == null) return;
    try {
      final preferences = await SharedPreferences.getInstance();
      if (!mounted || epoch != _epoch || _step != null) return;
      if (preferences.getBool(workspaceGuidePreference) != true) await _start();
    } catch (_) {
      /* Manual guide still works if local preferences fail. */
    }
  }

  Future<void> _start() async {
    if (widget.uid == null) return;
    final epoch = ++_epoch;
    try {
      _usage = await ref.read(nativeUsageProvider.future);
    } catch (_) {}
    if (!mounted || epoch != _epoch || widget.uid == null) return;
    _track(UsageEventEventEnum.tutorialStart, 0);
    _show(0);
  }

  void _track(UsageEventEventEnum event, int step) {
    _usage?.track(
      event,
      UsageEventScreenEnum.profile,
      action: UsageEventActionEnum.tutorial,
      step: step + 1,
    );
  }

  void _show(int step) {
    setState(() => _step = step);
    _track(UsageEventEventEnum.tutorialStep, step);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _step != step) return;
      _focus.requestFocus();
      final target = _targets[guideTargets[step]];
      if (target != null && target.mounted) {
        Scrollable.ensureVisible(
          target,
          alignment: 0.08,
          duration: Duration.zero,
        );
      }
    });
  }

  Future<void> _finish(bool complete) async {
    final step = _step;
    if (step == null) return;
    _track(
      complete
          ? UsageEventEventEnum.tutorialComplete
          : UsageEventEventEnum.tutorialSkip,
      step,
    );
    setState(() => _step = null);
    _replayFocus.requestFocus();
    try {
      await (await SharedPreferences.getInstance()).setBool(
        workspaceGuidePreference,
        true,
      );
    } catch (_) {
      /* No account or clinic data is stored. */
    }
  }

  @override
  void dispose() {
    _epoch++;
    _focus.dispose();
    _replayFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ar = ref.watch(appLanguageProvider) == 'ar';
    String t(String en, String arabic) => ar ? arabic : en;
    const titles = [
      'Find your clinic',
      'Keep track of appointments',
      'See your updates',
      'Manage your profile',
    ];
    const titlesAr = [
      'ابحث عن عيادتك',
      'تابع مواعيدك',
      'اطلع على التحديثات',
      'أدر ملفك الشخصي',
    ];
    const bodies = [
      'Browse clinics and their published times. Choose a time before confirming a booking.',
      'Review bookings and your queue position. Request arrival verification at the clinic; reception confirms your physical check-in.',
      'Your private inbox shows appointment updates. Only Mark as read acknowledges an update.',
      'Keep your details up to date. Clinic tools depend on your current permissions. This guide never changes a booking.',
    ];
    const bodiesAr = [
      'تصفح العيادات ومواعيدها المنشورة. اختر الوقت قبل تأكيد الحجز.',
      'راجع الحجوزات ودورك في الانتظار. اطلب التحقق عند وصولك؛ يؤكد الاستقبال حضورك الفعلي.',
      'يعرض صندوقك الخاص تحديثات المواعيد. تحديد كمقروء هو وحده ما يؤكد قراءتها.',
      'حدّث بياناتك. تعتمد أدوات العيادة على صلاحياتك الحالية. هذا الدليل لا يغير حجزًا.',
    ];
    final step = _step;
    return _GuideScope(
      host: this,
      child: Directionality(
        textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
        child: Stack(
          children: [
            widget.child,
            if (step != null)
              Positioned(
                left: 12,
                right: 12,
                bottom: 12,
                child: SafeArea(
                  top: false,
                  child: Center(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: 680,
                        maxHeight: MediaQuery.sizeOf(context).height * .45,
                      ),
                      child: Material(
                        color: const Color(0xfff5faf7),
                        elevation: 10,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                          side: const BorderSide(
                            color: Color(0xff08756d),
                            width: 2,
                          ),
                        ),
                        child: Focus(
                          focusNode: _focus,
                          onKeyEvent: (_, event) {
                            if (event.logicalKey.keyLabel == 'Escape') {
                              _finish(false);
                              return KeyEventResult.handled;
                            }
                            return KeyEventResult.ignored;
                          },
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.all(20),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Semantics(
                                  liveRegion: true,
                                  child: Text(
                                    '${t('Workspace guide', 'دليل مساحة العمل')} · \u2066${step + 1} / 4\u2069',
                                    style: Theme.of(
                                      context,
                                    ).textTheme.labelLarge,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Semantics(
                                  header: true,
                                  child: Text(
                                    ar ? titlesAr[step] : titles[step],
                                    style: Theme.of(
                                      context,
                                    ).textTheme.titleLarge,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(ar ? bodiesAr[step] : bodies[step]),
                                const SizedBox(height: 12),
                                Wrap(
                                  spacing: 12,
                                  runSpacing: 8,
                                  children: [
                                    TextButton(
                                      onPressed: () => _finish(false),
                                      child: Text(
                                        t('Skip guide', 'تخطي الدليل'),
                                      ),
                                    ),
                                    OutlinedButton(
                                      onPressed: step == 0
                                          ? null
                                          : () => _show(step - 1),
                                      child: Text(t('Back', 'السابق')),
                                    ),
                                    FilledButton(
                                      onPressed: step == 3
                                          ? () => _finish(true)
                                          : () => _show(step + 1),
                                      child: Text(
                                        step == 3
                                            ? t('Done', 'تم')
                                            : t('Next', 'التالي'),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _GuideScope extends InheritedWidget {
  const _GuideScope({required this.host, required super.child});
  final _NativeGuideHostState host;
  static _NativeGuideHostState? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_GuideScope>()?.host;
  @override
  bool updateShouldNotify(_GuideScope oldWidget) => true;
}

class NativeGuideReplay extends StatelessWidget {
  const NativeGuideReplay({super.key});
  @override
  Widget build(BuildContext context) {
    final host = _GuideScope.of(context);
    if (host == null || host.widget.uid == null) return const SizedBox.shrink();
    final ar = Directionality.of(context) == TextDirection.rtl;
    return TextButton.icon(
      focusNode: host._replayFocus,
      onPressed: host._start,
      icon: const Icon(Icons.help_outline),
      label: Text(ar ? 'دليل الاستخدام' : 'Show me around'),
    );
  }
}

class NativeGuideTarget extends StatelessWidget {
  const NativeGuideTarget({
    required this.target,
    required this.child,
    super.key,
  });
  final String target;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final host = _GuideScope.of(context);
    if (host == null) return child;
    host._targets[target] = context;
    final active = host._step != null && guideTargets[host._step!] == target;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: active
            ? Border.all(color: const Color(0xff08756d), width: 3)
            : null,
      ),
      child: child,
    );
  }
}
