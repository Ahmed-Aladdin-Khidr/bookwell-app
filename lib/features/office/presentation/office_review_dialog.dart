import 'package:bookwell_sdk/bookwell_sdk.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/i18n/app_language.dart';
import '../../../core/polling/native_foreground_poller.dart';
import '../../auth/data/auth_providers.dart';
import '../../profile/data/account_provider.dart';
import '../../patient_contact/domain/patient_contact.dart';
import '../domain/office_models.dart';

/// The reviewed intent and request ID stay fixed across uncertain retries.
/// Identity, membership and the foreground poller guard every visible review.
class OfficeReviewDialog extends ConsumerStatefulWidget {
  const OfficeReviewDialog({
    super.key,
    required this.uid,
    required this.clinic,
    required this.poller,
    required this.content,
    required this.apply,
    this.ackEn,
    this.ackAr,
    this.expectedPhone,
    this.collectName = false,
  });
  final String uid;
  final ClinicMembership clinic;
  final NativeForegroundPoller<OfficeDeskData> poller;
  final List<Widget> Function(bool ar) content;
  final Future<void> Function(CancelToken cancel, String? phone, String? name)
  apply;
  final bool collectName;
  final String? ackEn, ackAr, expectedPhone;
  @override
  ConsumerState<OfficeReviewDialog> createState() => _ReviewState();
}

class _ReviewState extends ConsumerState<OfficeReviewDialog> {
  final phone = TextEditingController(), name = TextEditingController();
  CancelToken? request;
  bool ack = false, busy = false, stale = false;
  String? error;
  String t(String en, String ar) =>
      ref.read(appLanguageProvider) == 'ar' ? ar : en;
  @override
  void dispose() {
    request?.cancel();
    phone.dispose();
    name.dispose();
    super.dispose();
  }

  bool get authorized {
    final identity = ref.read(authIdentityProvider).asData?.value;
    final memberships = ref
        .read(accountProvider(widget.uid))
        .asData
        ?.value
        .clinics;
    return identity?.uid == widget.uid &&
        identity?.verified == true &&
        memberships?.any(
              (m) =>
                  m.clinicId == widget.clinic.clinicId &&
                  m.role == widget.clinic.role &&
                  m.isOwner == widget.clinic.isOwner,
            ) ==
            true &&
        widget.poller.value.failure != PollingFailure.denied;
  }

  Future<void> apply() async {
    if (busy || stale || !authorized) return;
    final supplied = normalizeContactPhone(phone.text);
    if (widget.collectName &&
            (name.text.trim().isEmpty || name.text.trim().runes.length > 100) ||
        widget.ackEn != null && !ack ||
        widget.expectedPhone != null &&
            (supplied == null ||
                (normalizeContactPhone(widget.expectedPhone!) != null &&
                    supplied !=
                        normalizeContactPhone(widget.expectedPhone!)))) {
      setState(() => error = 'validation');
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      busy = true;
      error = null;
    });
    final cancel = CancelToken();
    request = cancel;
    try {
      await widget.apply(
        cancel,
        supplied,
        widget.collectName ? name.text.trim() : null,
      );
      if (mounted && !cancel.isCancelled) {
        if (authorized) {
          Navigator.pop(context, true);
        } else {
          widget.poller.blockAccess();
        }
      }
    } catch (failure) {
      if (mounted && !cancel.isCancelled) {
        final code = failure is DioException
            ? failure.response?.statusCode
            : null;
        if (code == 401 || code == 403) {
          widget.poller.blockAccess();
        } else {
          setState(() {
            stale = code == 404 || code == 409 || failure is FormatException;
            error = stale ? 'stale' : 'failed';
          });
        }
      }
    } finally {
      if (mounted && !cancel.isCancelled) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(authIdentityProvider);
    ref.watch(accountProvider(widget.uid));
    final ar = ref.watch(appLanguageProvider) == 'ar';
    return ValueListenableBuilder(
      valueListenable: widget.poller,
      builder: (context, snapshot, _) {
        if (!authorized) {
          return AlertDialog(
            title: Text(t('Clinic access changed', 'تغيرت صلاحيات العيادة')),
            content: Text(
              t(
                'Close this review and sign in again.',
                'أغلق المراجعة وسجّل الدخول مجددًا.',
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(t('Close', 'إغلاق')),
              ),
            ],
          );
        }
        return Directionality(
          textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
          child: AlertDialog(
            title: Text(t('Review before applying', 'راجع قبل التطبيق')),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ...widget.content(ar),
                  if (widget.collectName)
                    TextField(
                      key: const Key('office-review-name'),
                      controller: name,
                      enabled: !busy,
                      maxLength: 100,
                      decoration: InputDecoration(
                        labelText: t(
                          'Patient name (required)',
                          'اسم المريض (مطلوب)',
                        ),
                      ),
                    ),
                  if (widget.expectedPhone != null)
                    TextField(
                      key: const Key('office-review-phone'),
                      controller: phone,
                      keyboardType: TextInputType.phone,
                      textDirection: TextDirection.ltr,
                      enabled: !busy,
                      decoration: InputDecoration(
                        labelText: t(
                          'Patient phone with country code',
                          'هاتف المريض برمز الدولة',
                        ),
                      ),
                    ),
                  if (widget.ackEn != null)
                    CheckboxListTile(
                      key: const Key('office-review-ack'),
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      value: ack,
                      onChanged: busy
                          ? null
                          : (value) => setState(() => ack = value == true),
                      title: Text(ar ? widget.ackAr! : widget.ackEn!),
                    ),
                  if (error != null)
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        error == 'validation'
                            ? t(
                                'Match the patient phone and confirm the required review.',
                                'طابق هاتف المريض وأكد المراجعة المطلوبة.',
                              )
                            : error == 'stale'
                            ? t(
                                'This record or queue changed. Go back, refresh and review again.',
                                'تغير هذا السجل أو الدور. ارجع وحدّث البيانات ثم راجع مجددًا.',
                              )
                            : t(
                                'The change could not be confirmed. Retry this same reviewed request or go back to refresh.',
                                'تعذر تأكيد التغيير. أعد محاولة الطلب نفسه أو ارجع لتحديث البيانات.',
                              ),
                      ),
                    ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: busy ? null : () => Navigator.pop(context, false),
                child: Text(t('Edit / go back', 'تعديل / رجوع')),
              ),
              FilledButton(
                key: const Key('office-review-apply'),
                onPressed:
                    busy || stale || snapshot.busy || snapshot.failure != null
                    ? null
                    : apply,
                child: Text(
                  busy
                      ? t('Applying…', 'جارٍ التطبيق…')
                      : t(
                          'Apply reviewed action',
                          'تطبيق الإجراء بعد المراجعة',
                        ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
