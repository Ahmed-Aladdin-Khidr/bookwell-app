import '../../../core/analytics/native_usage_actions.dart';
import '../../../core/analytics/usage_preferences_sheet.dart';
import '../../../core/branding/bookwell_brand.dart';
import '../../auth/data/auth_providers.dart';
import 'dart:convert';
import 'dart:math';
import 'package:bookwell_sdk/bookwell_sdk.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/i18n/app_language.dart';
import '../../../core/network/api_providers.dart';
import '../data/team_provider.dart';

class NativeTeamScreen extends ConsumerStatefulWidget {
  const NativeTeamScreen({
    super.key,
    required this.uid,
    required this.clinicId,
    required this.clinicName,
  });
  final String uid, clinicName;
  final int clinicId;
  @override
  ConsumerState<NativeTeamScreen> createState() => _NativeTeamScreenState();
}

class _NativeTeamScreenState extends ConsumerState<NativeTeamScreen> {
  final _form = GlobalKey<FormState>(), _email = TextEditingController();
  InvitationCreateRoleEnum _role = InvitationCreateRoleEnum.practitioner;
  InvitationCreate? _pending;
  CancelToken? _request;
  StaffPage? _staff;
  InvitationsPage? _invitations;
  String? _link;
  bool _busy = false, _failed = false, _copied = false;
  String text(String en, String ar) =>
      ref.read(appLanguageProvider) == 'ar' ? ar : en;
  @override
  void dispose() {
    _request?.cancel();
    _email.dispose();
    super.dispose();
  }

  Future<void> _run(
    UsageEventActionEnum? kind,
    Future<void> Function(CancelToken) action,
  ) async {
    if (_busy) return;
    final finish = kind == null
        ? startNativeLoad(ref, UsageEventScreenEnum.staffTeam)
        : startNativeAction(ref, UsageEventScreenEnum.staffTeam, kind);
    setState(() {
      _busy = true;
      _failed = false;
    });
    final cancel = CancelToken();
    _request = cancel;
    try {
      await action(cancel);
      finish(
        cancel.isCancelled
            ? UsageEventOutcomeEnum.cancelled
            : UsageEventOutcomeEnum.success,
      );
    } catch (error) {
      finish(nativeOutcome(error));
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _refresh() {
    _staff = null;
    _invitations = null;
    ref.invalidate(clinicTeamProvider(widget.uid, widget.clinicId));
  }

  Future<void> _invite() async {
    if (!_form.currentState!.validate()) return;
    FocusManager.instance.primaryFocus?.unfocus();
    await _run(UsageEventActionEnum.inviteStaff, (cancel) async {
      final email = _email.text.trim().toLowerCase();
      if (_pending == null ||
          _pending!.email != email ||
          _pending!.role != _role) {
        final random = Random.secure();
        _pending = InvitationCreate(
          email: email,
          role: _role,
          requestId: base64UrlEncode(
            List.generate(24, (_) => random.nextInt(256)),
          ),
        );
      }
      final result =
          (await ref
                  .read(clinicApiProvider(widget.uid))
                  .getStaffApi()
                  .createInvitation(
                    clinicId: widget.clinicId,
                    invitationCreate: _pending!,
                    cancelToken: cancel,
                  ))
              .data;
      if (result == null) throw const FormatException('missing_invitation');
      if (!mounted || cancel.isCancelled) return;
      setState(() {
        _link = Uri.https(
          'app.bookwell.aladdinpop.com',
          ref.read(appLanguageProvider) == 'ar' ? '/ar/app/' : '/app/',
        ).replace(fragment: 'invite=${result.token}').toString();
        _copied = false;
        _pending = null;
        _email.clear();
        _refresh();
      });
    });
  }

  Future<void> _confirm({
    StaffMember? member,
    StaffInvitation? invitation,
  }) async {
    final remove = member != null;
    final agreed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          remove
              ? text('Remove access', 'إلغاء الوصول')
              : text('Revoke invitation', 'إلغاء الدعوة'),
        ),
        content: Text(
          '${member?.email ?? invitation!.email}\n\n${remove ? text('This removes access to this clinic. Other clinics and the account are unchanged.', 'سيُلغى الوصول لهذه العيادة فقط. لن تتغير العيادات الأخرى أو الحساب.') : text('This invitation link will stop working.', 'سيتوقف رابط الدعوة عن العمل.')}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(text('Cancel', 'إلغاء')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(text('Confirm', 'تأكيد')),
          ),
        ],
      ),
    );
    if (agreed != true || !mounted) return;
    await _run(
      remove
          ? UsageEventActionEnum.removeStaff
          : UsageEventActionEnum.revokeInvite,
      (cancel) async {
        final api = ref.read(clinicApiProvider(widget.uid)).getStaffApi();
        if (remove) {
          await api.removeStaff(
            clinicId: widget.clinicId,
            accountId: member.accountId,
            cancelToken: cancel,
          );
        } else {
          await api.revokeInvitation(
            clinicId: widget.clinicId,
            invitationId: invitation!.id,
            cancelToken: cancel,
          );
        }
        if (mounted && !cancel.isCancelled) {
          setState(() {
            _link = null;
            _refresh();
          });
        }
      },
    );
  }

  String _expiry(int milliseconds) {
    final date = DateTime.fromMillisecondsSinceEpoch(milliseconds);
    final local = MaterialLocalizations.of(context);
    return '${local.formatMediumDate(date)} ${local.formatTimeOfDay(TimeOfDay.fromDateTime(date))}';
  }

  @override
  Widget build(BuildContext context) {
    final language = ref.watch(appLanguageProvider), ar = language == 'ar';
    ref.listen(authIdentityProvider, (previous, next) {
      final identity = next.asData?.value;
      if (identity?.uid != widget.uid || identity?.verified != true) {
        _request?.cancel();
        _link = null;
        _pending = null;
        _staff = null;
        _invitations = null;
        _email.clear();
      }
    });
    final identity = ref.watch(authIdentityProvider);
    if (identity.asData?.value?.uid != widget.uid ||
        identity.asData?.value?.verified != true) {
      return Scaffold(
        appBar: AppBar(
          title: const BookwellBrand(),
          actions: const [UsageLanguageAction(), UsagePrivacyAction()],
        ),
        body: Center(
          child: Text(
            identity.isLoading
                ? text('Please wait…', 'يرجى الانتظار…')
                : text(
                    'Sign in again to view your clinic team.',
                    'سجّل الدخول مجددًا لعرض فريق عيادتك.',
                  ),
          ),
        ),
      );
    }
    ref.watch(clinicApiProvider(widget.uid));
    final snapshot = ref.watch(clinicTeamProvider(widget.uid, widget.clinicId));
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
              Semantics(
                header: true,
                child: Text(
                  text('Clinic team', 'فريق العيادة'),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                widget.clinicName,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 16),
              if (_failed)
                Semantics(
                  liveRegion: true,
                  child: Text(
                    text(
                      'We couldn’t complete that request. Please try again.',
                      'تعذر إكمال الطلب. حاول مرة أخرى.',
                    ),
                  ),
                ),
              ...snapshot.when(
                loading: () => [
                  const Center(child: CircularProgressIndicator()),
                ],
                error: (_, _) => [
                  Text(
                    text(
                      'Your team could not be loaded.',
                      'تعذر تحميل الفريق.',
                    ),
                  ),
                  OutlinedButton(
                    onPressed: () => ref.invalidate(
                      clinicTeamProvider(widget.uid, widget.clinicId),
                    ),
                    child: Text(text('Try again', 'حاول مرة أخرى')),
                  ),
                ],
                data: (team) {
                  final staff = _staff ?? team.staff,
                      invitations = _invitations ?? team.invitations;
                  return [
                    Text(
                      text('Team members', 'أعضاء الفريق'),
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    for (final member in staff.members)
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(member.name),
                              Text(
                                member.email,
                                textDirection: TextDirection.ltr,
                              ),
                              Text(
                                member.isOwner
                                    ? text('Owner', 'المالك')
                                    : member.role ==
                                          StaffMemberRoleEnum.receptionist
                                    ? text(
                                        'Office assistant',
                                        'مساعد مكتب العيادة',
                                      )
                                    : text('Practitioner', 'ممارس صحي'),
                              ),
                              if (!member.isOwner)
                                OutlinedButton(
                                  onPressed: _busy
                                      ? null
                                      : () => _confirm(member: member),
                                  child: Text(
                                    text('Remove access', 'إلغاء الوصول'),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    if (staff.nextAfter != null)
                      OutlinedButton(
                        onPressed: _busy
                            ? null
                            : () => _run(null, (cancel) async {
                                final page =
                                    (await ref
                                            .read(clinicApiProvider(widget.uid))
                                            .getStaffApi()
                                            .getStaff(
                                              clinicId: widget.clinicId,
                                              after: staff.nextAfter,
                                              limit: 25,
                                              cancelToken: cancel,
                                            ))
                                        .data;
                                if (page == null) {
                                  throw const FormatException('missing_staff');
                                }
                                if (mounted && !cancel.isCancelled) {
                                  setState(
                                    () => _staff = StaffPage(
                                      members: [
                                        ...staff.members,
                                        ...page.members,
                                      ],
                                      nextAfter: page.nextAfter,
                                    ),
                                  );
                                }
                              }),
                        child: Text(
                          text(
                            'Show more team members',
                            'عرض المزيد من أعضاء الفريق',
                          ),
                        ),
                      ),
                    const SizedBox(height: 20),
                    Form(
                      key: _form,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TextFormField(
                            controller: _email,
                            enabled: !_busy,
                            keyboardType: TextInputType.emailAddress,
                            autocorrect: false,
                            enableSuggestions: false,
                            textDirection: TextDirection.ltr,
                            decoration: InputDecoration(
                              labelText: text('Staff email', 'بريد الموظف'),
                            ),
                            maxLength: 254,
                            onChanged: (_) => setState(() => _link = null),
                            validator: (value) =>
                                RegExp(
                                  r'^[^\s@]+@[^\s@]+\.[^\s@]+$',
                                ).hasMatch(value?.trim() ?? '')
                                ? null
                                : text(
                                    'Enter a valid email.',
                                    'أدخل بريدًا صالحًا.',
                                  ),
                          ),
                          DropdownButtonFormField<InvitationCreateRoleEnum>(
                            isExpanded: true,
                            initialValue: _role,
                            decoration: InputDecoration(
                              labelText: text('Role', 'الدور'),
                            ),
                            items: [
                              DropdownMenuItem(
                                value: InvitationCreateRoleEnum.practitioner,
                                child: Text(text('Practitioner', 'ممارس صحي')),
                              ),
                              DropdownMenuItem(
                                value: InvitationCreateRoleEnum.receptionist,
                                child: Text(
                                  text(
                                    'Office assistant',
                                    'مساعد مكتب العيادة',
                                  ),
                                ),
                              ),
                            ],
                            onChanged: _busy
                                ? null
                                : (role) {
                                    if (role != null) {
                                      setState(() {
                                        _role = role;
                                        _link = null;
                                      });
                                    }
                                  },
                          ),
                          const SizedBox(height: 12),
                          FilledButton(
                            onPressed: _busy ? null : _invite,
                            child: Text(
                              _busy
                                  ? text('Please wait…', 'يرجى الانتظار…')
                                  : text('Create invitation', 'إنشاء دعوة'),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_link != null) ...[
                      const SizedBox(height: 16),
                      Text(
                        text('Private invitation link', 'رابط دعوة خاص'),
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      SelectableText(_link!, textDirection: TextDirection.ltr),
                      Text(
                        text(
                          'Share only with the invited person. They must sign in with the same email. No email has been sent. Links expire after 72 hours.',
                          'شارك الرابط مع الشخص المدعو فقط. يجب تسجيل الدخول بالبريد نفسه. لم تُرسل رسالة بريد. تنتهي الدعوة بعد 72 ساعة.',
                        ),
                      ),
                      OutlinedButton(
                        onPressed: () async {
                          try {
                            await Clipboard.setData(
                              ClipboardData(text: _link!),
                            );
                            if (mounted) setState(() => _copied = true);
                          } catch (_) {
                            if (mounted) setState(() => _failed = true);
                          }
                        },
                        child: Text(text('Copy link', 'نسخ الرابط')),
                      ),
                      if (_copied)
                        Semantics(
                          liveRegion: true,
                          child: Text(text('Link copied.', 'تم نسخ الرابط.')),
                        ),
                    ],
                    const SizedBox(height: 24),
                    Text(
                      text('Invitations', 'الدعوات'),
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    if (invitations.invitations.isEmpty)
                      Text(text('No invitations yet.', 'لا توجد دعوات بعد.')),
                    for (final invitation in invitations.invitations)
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                invitation.email,
                                textDirection: TextDirection.ltr,
                              ),
                              Text(
                                invitation.role ==
                                        StaffInvitationRoleEnum.practitioner
                                    ? text('Practitioner', 'ممارس صحي')
                                    : text(
                                        'Office assistant',
                                        'مساعد مكتب العيادة',
                                      ),
                              ),
                              Text(switch (invitation.status) {
                                StaffInvitationStatusEnum.pending => text(
                                  'Pending',
                                  'قيد الانتظار',
                                ),
                                StaffInvitationStatusEnum.accepted => text(
                                  'Accepted',
                                  'مقبولة',
                                ),
                                StaffInvitationStatusEnum.revoked => text(
                                  'Revoked',
                                  'ملغاة',
                                ),
                                StaffInvitationStatusEnum.expired => text(
                                  'Expired',
                                  'منتهية',
                                ),
                              }),
                              Text(
                                '${text('Expires', 'تنتهي')}: ${_expiry(invitation.expiresAt)}',
                              ),
                              if (invitation.status ==
                                  StaffInvitationStatusEnum.pending)
                                OutlinedButton(
                                  onPressed: _busy
                                      ? null
                                      : () => _confirm(invitation: invitation),
                                  child: Text(
                                    text('Revoke invitation', 'إلغاء الدعوة'),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    if (invitations.nextAfter != null)
                      OutlinedButton(
                        onPressed: _busy
                            ? null
                            : () => _run(null, (cancel) async {
                                final page =
                                    (await ref
                                            .read(clinicApiProvider(widget.uid))
                                            .getStaffApi()
                                            .getInvitations(
                                              clinicId: widget.clinicId,
                                              after: invitations.nextAfter,
                                              limit: 25,
                                              cancelToken: cancel,
                                            ))
                                        .data;
                                if (page == null) {
                                  throw const FormatException(
                                    'missing_invitations',
                                  );
                                }
                                if (mounted && !cancel.isCancelled) {
                                  setState(
                                    () => _invitations = InvitationsPage(
                                      invitations: [
                                        ...invitations.invitations,
                                        ...page.invitations,
                                      ],
                                      nextAfter: page.nextAfter,
                                    ),
                                  );
                                }
                              }),
                        child: Text(
                          text(
                            'Show more invitations',
                            'عرض المزيد من الدعوات',
                          ),
                        ),
                      ),
                  ];
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
