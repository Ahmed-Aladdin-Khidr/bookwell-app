import 'dart:math';
import 'package:bookwell_sdk/bookwell_sdk.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/analytics/native_usage_actions.dart';
import '../../../core/analytics/usage_preferences_sheet.dart';
import '../../../core/branding/bookwell_brand.dart';
import '../../../core/i18n/app_language.dart';
import '../../../core/network/api_providers.dart';
import '../../auth/data/auth_providers.dart';
import '../data/calendly_provider.dart';

class NativeCalendlyScreen extends ConsumerStatefulWidget {
  const NativeCalendlyScreen({
    super.key,
    required this.uid,
    required this.clinicId,
  });
  final String uid;
  final int clinicId;
  @override
  ConsumerState<NativeCalendlyScreen> createState() =>
      _NativeCalendlyScreenState();
}

class _NativeCalendlyScreenState extends ConsumerState<NativeCalendlyScreen>
    with WidgetsBindingObserver {
  CancelToken? _request;
  bool _busy = false, _failed = false;
  int? _confirmVersion;
  CalendlyDisconnect? _pending;
  String text(String en, String ar) =>
      ref.read(appLanguageProvider) == 'ar' ? ar : en;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didUpdateWidget(covariant NativeCalendlyScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.uid != widget.uid || oldWidget.clinicId != widget.clinicId) {
      _request?.cancel();
      _pending = null;
      _confirmVersion = null;
      _busy = false;
      _failed = false;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _request?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted && !_busy) _refresh();
  }

  void _refresh() {
    setState(() {
      _failed = false;
      _confirmVersion = null;
    });
    ref.invalidate(clinicianCalendlyProvider(widget.uid, widget.clinicId));
  }

  bool get _current {
    final user = ref.read(authIdentityProvider).asData?.value;
    return user?.uid == widget.uid && user?.verified == true;
  }

  Future<void> _browser() async {
    if (_busy || !_current) return;
    final finish = startNativeAction(
      ref,
      UsageEventScreenEnum.clinicianIntegrations,
      UsageEventActionEnum.connectCalendly,
    );
    setState(() {
      _busy = true;
      _failed = false;
      _confirmVersion = null;
    });
    try {
      final ar = ref.read(appLanguageProvider) == 'ar';
      final opened = await launchUrl(
        Uri.parse(
          'https://app.booking.aladdinpop.com/${ar ? 'ar/app/' : 'app/'}',
        ),
        mode: LaunchMode.externalApplication,
      );
      if (!opened) throw StateError('browser_unavailable');
      finish(UsageEventOutcomeEnum.success);
    } catch (error) {
      finish(nativeOutcome(error));
      if (mounted && _current) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _disconnect(CalendlyConnection connection) async {
    if (_busy || !_current || _confirmVersion != connection.version) return;
    setState(() {
      _busy = true;
      _failed = false;
    });
    final cancel = CancelToken();
    _request = cancel;
    final finish = startNativeAction(
      ref,
      UsageEventScreenEnum.clinicianIntegrations,
      UsageEventActionEnum.disconnectCalendly,
    );
    try {
      if (_pending?.expectedVersion != connection.version) {
        final random = Random.secure();
        final hex = List.generate(16, (_) => random.nextInt(256));
        hex[6] = (hex[6] & 15) | 64;
        hex[8] = (hex[8] & 63) | 128;
        final id = hex.map((v) => v.toRadixString(16).padLeft(2, '0')).join();
        _pending = CalendlyDisconnect(
          confirmDisconnect: true,
          expectedVersion: connection.version,
          requestId:
              '${id.substring(0, 8)}-${id.substring(8, 12)}-${id.substring(12, 16)}-${id.substring(16, 20)}-${id.substring(20)}',
        );
      }
      final result =
          (await ref
                  .read(clinicApiProvider(widget.uid))
                  .getCalendlyApi()
                  .disconnectCalendly(
                    clinicId: widget.clinicId,
                    calendlyDisconnect: _pending!,
                    cancelToken: cancel,
                  ))
              .data;
      if (result == null) {
        throw const FormatException('missing_calendly_connection');
      }
      if (!mounted || cancel.isCancelled || !_current) {
        finish(UsageEventOutcomeEnum.cancelled);
        return;
      }
      _pending = null;
      _confirmVersion = null;
      ref.invalidate(clinicianCalendlyProvider(widget.uid, widget.clinicId));
      finish(UsageEventOutcomeEnum.success);
    } catch (error) {
      finish(nativeOutcome(error));
      if (mounted && _current) {
        setState(() {
          _failed = true;
          _confirmVersion = null;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ar = ref.watch(appLanguageProvider) == 'ar',
        identity = ref.watch(authIdentityProvider).asData?.value;
    ref.listen(authIdentityProvider, (_, next) {
      if (next.asData?.value?.uid != widget.uid ||
          next.asData?.value?.verified != true) {
        _request?.cancel();
        _pending = null;
        _confirmVersion = null;
      }
    });
    final valid = identity?.uid == widget.uid && identity?.verified == true;
    final state = valid
        ? ref.watch(clinicianCalendlyProvider(widget.uid, widget.clinicId))
        : null;
    final value = state?.asData?.value;
    final status = switch (value?.status) {
      CalendlyConnectionStatusEnum.connected => text('Connected', 'مرتبط'),
      CalendlyConnectionStatusEnum.authorizing => text(
        'Waiting for Calendly approval',
        'بانتظار موافقة Calendly',
      ),
      CalendlyConnectionStatusEnum.pendingConfirmation => text(
        'Finish approval in your browser',
        'أكمل الموافقة في المتصفح',
      ),
      CalendlyConnectionStatusEnum.reconnectRequired => text(
        'Reconnect required',
        'يلزم إعادة الربط',
      ),
      _ => text('Not connected', 'غير مرتبط'),
    };
    return Directionality(
      textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        appBar: AppBar(
          title: const BookwellBrand(),
          actions: const [UsageLanguageAction(), UsagePrivacyAction()],
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                text('Your Calendly connection', 'ربط حسابك في Calendly'),
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 16),
              if (!valid)
                Text(
                  text(
                    'Sign in again to view this connection.',
                    'سجّل الدخول مجددًا لعرض هذا الربط.',
                  ),
                )
              else ...[
                Text(
                  text(
                    'Optional: use your own Calendly account. This connection reads your provider identity only. No patient details are shared and no calendar bookings are created.',
                    'اختياري: استخدم حسابك الخاص في Calendly. يقرأ هذا الربط هوية حسابك فقط، ولا يشارك بيانات المرضى أو ينشئ حجوزات في التقويم.',
                  ),
                ),
                const SizedBox(height: 16),
                if (_failed || state!.hasError)
                  Text(
                    text(
                      'Unable to update this connection. Refresh its status before trying again.',
                      'تعذر تحديث الربط. حدّث الحالة قبل المحاولة مرة أخرى.',
                    ),
                    semanticsLabel: text('Connection error', 'خطأ في الربط'),
                  )
                else if (state.isLoading)
                  const Center(child: CircularProgressIndicator())
                else if (value != null) ...[
                  Text(status),
                  if (value.providerName != null) Text(value.providerName!),
                  if (value.providerEmail != null)
                    Text(
                      value.providerEmail!,
                      textDirection: TextDirection.ltr,
                    ),
                  if (value.revocationPending)
                    Text(
                      text(
                        'Disconnected locally. Provider cleanup is pending.',
                        'تم الفصل محليًا. إلغاء صلاحية الوصول لدى المزود قيد الانتظار.',
                      ),
                    ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: _busy ? null : _browser,
                    child: Text(
                      text(
                        'Continue in secure browser',
                        'المتابعة في المتصفح الآمن',
                      ),
                    ),
                  ),
                  Text(
                    text(
                      'Sign in with the same Bookwell account, open this clinic’s Calendly settings and finish approval there. Return here and refresh.',
                      'سجّل الدخول بحساب Bookwell نفسه، وافتح إعدادات Calendly لهذه العيادة وأكمل الموافقة هناك، ثم ارجع وحدّث الحالة.',
                    ),
                  ),
                  if (value.status !=
                      CalendlyConnectionStatusEnum.notConnected) ...[
                    const SizedBox(height: 12),
                    if (_confirmVersion == value.version) ...[
                      Text(
                        text(
                          'Disconnect from this clinic?',
                          'هل تريد فصل الحساب عن هذه العيادة؟',
                        ),
                      ),
                      FilledButton(
                        onPressed: _busy ? null : () => _disconnect(value),
                        child: Text(text('Confirm disconnect', 'تأكيد الفصل')),
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton(
                        onPressed: _busy
                            ? null
                            : () => setState(() => _confirmVersion = null),
                        child: Text(text('Keep connection', 'الاحتفاظ بالربط')),
                      ),
                    ] else
                      OutlinedButton(
                        onPressed: _busy
                            ? null
                            : () => setState(
                                () => _confirmVersion = value.version,
                              ),
                        child: Text(
                          text('Disconnect Calendly', 'فصل Calendly'),
                        ),
                      ),
                  ],
                ],
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: _busy ? null : _refresh,
                  child: Text(text('Refresh status', 'تحديث الحالة')),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
