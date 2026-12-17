import 'package:bookwell_sdk/bookwell_sdk.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/i18n/app_language.dart';
import '../data/invitation_flow.dart';

class NativeInvitationPanel extends ConsumerStatefulWidget {
  const NativeInvitationPanel({super.key, required this.uid});
  final String uid;
  @override
  ConsumerState<NativeInvitationPanel> createState() =>
      _NativeInvitationPanelState();
}

class _NativeInvitationPanelState extends ConsumerState<NativeInvitationPanel> {
  final _link = TextEditingController();
  @override
  void dispose() {
    _link.dispose();
    super.dispose();
  }

  String text(String en, String ar) =>
      ref.read(appLanguageProvider) == 'ar' ? ar : en;
  void _review() {
    final current = ref.read(invitationFlowProvider(widget.uid));
    if (current.busy) return;
    FocusManager.instance.primaryFocus?.unfocus();
    final link = _link.text;
    _link.clear();
    ref.read(invitationFlowProvider(widget.uid).notifier).review(link);
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(appLanguageProvider);
    final state = ref.watch(invitationFlowProvider(widget.uid)),
        flow = ref.read(invitationFlowProvider(widget.uid).notifier),
        preview = state.preview;
    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      title: Text(text('Have a clinic invitation?', 'هل لديك دعوة لعيادة؟')),
      onExpansionChanged: (opened) {
        if (!opened) {
          _link.clear();
          flow.dismiss();
        }
      },
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (preview == null) ...[
                Text(
                  text(
                    'Paste the private link your clinic shared with you. Sign in with the invited email.',
                    'ألصق الرابط الخاص الذي شاركته العيادة معك. سجّل الدخول بالبريد المدعو.',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _link,
                  enabled: !state.busy,
                  obscureText: true,
                  enableSuggestions: false,
                  autocorrect: false,
                  keyboardType: TextInputType.url,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _review(),
                  textDirection: TextDirection.ltr,
                  maxLength: 2048,
                  decoration: InputDecoration(
                    labelText: text(
                      'Private invitation link',
                      'رابط الدعوة الخاص',
                    ),
                  ),
                ),
                FilledButton(
                  onPressed: state.busy ? null : _review,
                  child: Text(
                    state.busy
                        ? text('Checking invitation…', 'جارٍ التحقق من الدعوة…')
                        : text('Review invitation', 'مراجعة الدعوة'),
                  ),
                ),
              ],
              if (state.invalid)
                Semantics(
                  liveRegion: true,
                  child: Text(
                    text(
                      'Use the full invitation link shared by your clinic.',
                      'استخدم رابط الدعوة الكامل الذي شاركته العيادة.',
                    ),
                  ),
                ),
              if (preview != null) ...[
                Semantics(
                  header: true,
                  child: Text(
                    preview.clinicName,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                Text(
                  preview.role == InvitationPreviewRoleEnum.practitioner
                      ? text('Role: Practitioner', 'الدور: ممارس صحي')
                      : text(
                          'Role: Office assistant',
                          'الدور: مساعد مكتب العيادة',
                        ),
                ),
                Text(
                  '${text('Expires', 'تنتهي')}: ${MaterialLocalizations.of(context).formatMediumDate(DateTime.fromMillisecondsSinceEpoch(preview.expiresAt))} ${MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay.fromDateTime(DateTime.fromMillisecondsSinceEpoch(preview.expiresAt)))}',
                ),
                Text(
                  preview.status == InvitationPreviewStatusEnum.accepted
                      ? text(
                          'You already joined this clinic.',
                          'لقد انضممت لهذه العيادة بالفعل.',
                        )
                      : text(
                          'Review the clinic and role before granting staff access.',
                          'راجع العيادة والدور قبل منح وصول الموظفين.',
                        ),
                ),
                FilledButton(
                  onPressed: state.busy ? null : flow.join,
                  child: Text(
                    state.busy
                        ? text('Joining…', 'جارٍ الانضمام…')
                        : preview.status == InvitationPreviewStatusEnum.accepted
                        ? text(
                            'Continue to your clinics',
                            'المتابعة إلى عياداتك',
                          )
                        : text('Join this clinic', 'الانضمام لهذه العيادة'),
                  ),
                ),
              ],
              if (state.failed)
                Semantics(
                  liveRegion: true,
                  child: Text(
                    state.joining
                        ? text(
                            'We couldn’t confirm joining. Try again to check the result safely.',
                            'تعذر تأكيد الانضمام. حاول مرة أخرى للتحقق من النتيجة بأمان.',
                          )
                        : text(
                            'Check that you’re signed in with the invited email, or ask the owner for a new link.',
                            'تأكد من تسجيل الدخول بالبريد المدعو أو اطلب رابطًا جديدًا من المالك.',
                          ),
                  ),
                ),
              if (state.canRetry)
                OutlinedButton(
                  onPressed: state.busy ? null : flow.retry,
                  child: Text(text('Try again', 'حاول مرة أخرى')),
                ),
              TextButton(
                onPressed: state.busy
                    ? null
                    : () {
                        _link.clear();
                        flow.dismiss();
                      },
                child: Text(text('Dismiss invitation', 'تجاهل الدعوة')),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
