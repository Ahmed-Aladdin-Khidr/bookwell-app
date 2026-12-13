import '../../notifications/presentation/native_notification_action.dart';
import '../../appointments/presentation/native_booking_screen.dart';
import 'package:bookwell_sdk/bookwell_sdk.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/analytics/native_usage_actions.dart';
import '../../../core/analytics/usage_preferences_sheet.dart';
import '../../../core/branding/bookwell_brand.dart';
import '../../../core/i18n/app_language.dart';
import '../../../core/network/api_providers.dart';
import '../../auth/data/auth_providers.dart';
import '../data/availability_providers.dart';
import 'native_slot_editor.dart';
import 'slot_card.dart';

class NativeAvailabilityScreen extends ConsumerWidget {
  const NativeAvailabilityScreen({
    required this.uid,
    required this.clinic,
    required this.accountId,
    super.key,
  });
  final String uid;
  final ClinicMembership clinic;
  final int accountId;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ar = ref.watch(appLanguageProvider) == 'ar',
        identity = ref.watch(authIdentityProvider).asData?.value;
    String t(String en, String arabic) => ar ? arabic : en;
    final allowed =
        identity?.uid == uid &&
        identity?.verified == true &&
        (clinic.isOwner || clinic.role != ClinicMembershipRoleEnum.patient);
    final provider = managedSlotsProvider(uid, clinic.clinicId);
    return Directionality(
      textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        appBar: AppBar(
          title: const BookwellBrand(),
          actions: const [
            NativeNotificationAction(),
            UsageLanguageAction(),
            UsagePrivacyAction(),
          ],
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: !allowed
                  ? Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        t(
                          'Sign in again to manage clinic times.',
                          'سجّل الدخول مجددًا لإدارة أوقات العيادة.',
                        ),
                      ),
                    )
                  : ref
                        .watch(provider)
                        .when(
                          skipLoadingOnRefresh: false,
                          loading: () =>
                              const Center(child: CircularProgressIndicator()),
                          error: (_, _) => _AvailabilityError(
                            message: t(
                              'Appointment times could not be loaded. Check your clinic access or try again.',
                              'تعذر تحميل أوقات المواعيد. تحقق من وصولك للعيادة أو حاول مجددًا.',
                            ),
                            retry: () => ref.invalidate(provider),
                            arabic: ar,
                          ),
                          data: (page) => _ManagedTimes(
                            key: ValueKey('$uid:${clinic.clinicId}'),
                            uid: uid,
                            clinic: clinic,
                            accountId: accountId,
                            initial: page,
                          ),
                        ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ManagedTimes extends ConsumerStatefulWidget {
  const _ManagedTimes({
    required this.uid,
    required this.clinic,
    required this.accountId,
    required this.initial,
    super.key,
  });
  final String uid;
  final ClinicMembership clinic;
  final int accountId;
  final ManagedSlotPage initial;
  @override
  ConsumerState<_ManagedTimes> createState() => _ManagedTimesState();
}

class _ManagedTimesState extends ConsumerState<_ManagedTimes> {
  late List<ManagedSlot> _slots = List.of(widget.initial.slots);
  late String? _next = widget.initial.nextAfter;
  CancelToken? _request;
  bool _busy = false, _failed = false;
  String t(String en, String ar) =>
      ref.read(appLanguageProvider) == 'ar' ? ar : en;
  @override
  void dispose() {
    _request?.cancel();
    super.dispose();
  }

  Future<void> _more() async {
    if (_busy || _next == null) return;
    setState(() {
      _busy = true;
      _failed = false;
    });
    final cancel = CancelToken();
    _request = cancel;
    final finish = startNativeLoad(
      ref,
      UsageEventScreenEnum.clinicAvailability,
    );
    try {
      final page =
          (await ref
                  .read(clinicApiProvider(widget.uid))
                  .getAvailabilityApi()
                  .listManagedSlots(
                    clinicId: widget.clinic.clinicId,
                    after: _next,
                    limit: 20,
                    cancelToken: cancel,
                  ))
              .data;
      if (page == null) throw const FormatException('missing_availability');
      finish(UsageEventOutcomeEnum.success);
      if (mounted && !cancel.isCancelled) {
        setState(() {
          _slots.addAll(
            page.slots.where(
              (slot) => !_slots.any((item) => item.id == slot.id),
            ),
          );
          _next = page.nextAfter;
        });
      }
    } catch (error) {
      finish(nativeOutcome(error));
      if (mounted && !cancel.isCancelled) {
        if (error is DioException &&
            [401, 403].contains(error.response?.statusCode)) {
          ref.invalidate(
            managedSlotsProvider(widget.uid, widget.clinic.clinicId),
          );
        } else {
          setState(() => _failed = true);
        }
      }
    } finally {
      if (mounted && !cancel.isCancelled) setState(() => _busy = false);
    }
  }

  Future<void> _add() async {
    final slot = await Navigator.of(context).push<ManagedSlot>(
      MaterialPageRoute(
        settings: const RouteSettings(name: 'slot_editor'),
        builder: (_) => NativeSlotEditor(
          uid: widget.uid,
          clinic: widget.clinic,
          accountId: widget.accountId,
        ),
      ),
    );
    if (slot != null && mounted) {
      setState(() {
        _slots.removeWhere((item) => item.id == slot.id);
        _slots.add(slot);
        _slots.sort((a, b) {
          final order = a.startsAt.compareTo(b.startsAt);
          return order == 0 ? a.id.compareTo(b.id) : order;
        });
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(t('Appointment time added.', 'تمت إضافة وقت الموعد.')),
        ),
      );
    }
  }

  Future<void> _withdraw(ManagedSlot slot) async {
    if (_busy) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(t('Withdraw time', 'سحب الوقت')),
        content: Text(
          t(
            'Patients will no longer see this available time.',
            'لن يرى المرضى هذا الوقت المتاح بعد السحب.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(t('Keep time', 'إبقاء الوقت')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(t('Confirm withdrawal', 'تأكيد السحب')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _busy = true;
      _failed = false;
    });
    final cancel = CancelToken();
    _request = cancel;
    final finish = startNativeAction(
      ref,
      UsageEventScreenEnum.clinicAvailability,
      UsageEventActionEnum.cancelSlot,
    );
    try {
      final updated =
          (await ref
                  .read(clinicApiProvider(widget.uid))
                  .getAvailabilityApi()
                  .cancelSlot(
                    clinicId: widget.clinic.clinicId,
                    slotId: slot.id,
                    cancelToken: cancel,
                  ))
              .data;
      if (updated == null) throw const FormatException('missing_availability');
      finish(UsageEventOutcomeEnum.success);
      if (mounted && !cancel.isCancelled) {
        setState(() {
          _slots = _slots
              .map((item) => item.id == updated.id ? updated : item)
              .toList();
        });
      }
    } catch (error) {
      finish(nativeOutcome(error));
      if (mounted && !cancel.isCancelled) {
        if (error is DioException &&
            [401, 403].contains(error.response?.statusCode)) {
          ref.invalidate(
            managedSlotsProvider(widget.uid, widget.clinic.clinicId),
          );
        } else {
          setState(() => _failed = true);
        }
      }
    } finally {
      if (mounted && !cancel.isCancelled) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ar = ref.watch(appLanguageProvider) == 'ar';
    final canCreate =
        widget.clinic.isOwner ||
        [
          ClinicMembershipRoleEnum.practitioner,
          ClinicMembershipRoleEnum.dentist,
        ].contains(widget.clinic.role);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
      children: [
        Text(
          t('Appointment times', 'أوقات المواعيد'),
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 8),
        Text(widget.clinic.name),
        Text(widget.clinic.timezone, textDirection: TextDirection.ltr),
        const SizedBox(height: 16),
        if (canCreate)
          FilledButton.icon(
            onPressed: _busy ? null : _add,
            icon: const Icon(Icons.add),
            label: Text(t('Add an appointment time', 'إضافة وقت موعد')),
          ),
        if (_busy) const LinearProgressIndicator(),
        if (_failed)
          Text(
            t(
              'This request could not be completed. Refresh the list or try again.',
              'تعذر إكمال الطلب. حدّث القائمة أو حاول مجددًا.',
            ),
          ),
        if (_slots.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Text(
              t(
                'No appointment times are available yet.',
                'لا توجد أوقات مواعيد متاحة بعد.',
              ),
            ),
          ),
        for (final slot in _slots)
          NativeSlotCard(
            slot: publicSlotFromManaged(slot),
            zone: widget.clinic.timezone,
            arabic: ar,
            status: slot.status,
            busy: _busy,
            withdraw:
                canCreate &&
                    slot.status == ManagedSlotStatusEnum.open &&
                    (widget.clinic.isOwner ||
                        slot.practitionerId == widget.accountId)
                ? () => _withdraw(slot)
                : null,
          ),
        if (_next != null)
          OutlinedButton(
            onPressed: _busy ? null : _more,
            child: Text(t('Show more times', 'عرض المزيد من الأوقات')),
          ),
        TextButton(
          onPressed: _busy
              ? null
              : () => ref.invalidate(
                  managedSlotsProvider(widget.uid, widget.clinic.clinicId),
                ),
          child: Text(t('Refresh times', 'تحديث الأوقات')),
        ),
      ],
    );
  }
}

class NativePublicAvailabilityScreen extends ConsumerWidget {
  const NativePublicAvailabilityScreen({required this.clinic, super.key});
  final PublicClinic clinic;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ar = ref.watch(appLanguageProvider) == 'ar',
        provider = publicSlotsProvider(clinic.slug);
    String t(String en, String arabic) => ar ? arabic : en;
    return Directionality(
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
              child: ref
                  .watch(provider)
                  .when(
                    skipLoadingOnRefresh: false,
                    loading: () =>
                        const Center(child: CircularProgressIndicator()),
                    error: (_, _) => _AvailabilityError(
                      message: t(
                        'Appointment times could not be loaded. Please try again.',
                        'تعذر تحميل أوقات المواعيد. حاول مرة أخرى.',
                      ),
                      retry: () => ref.invalidate(provider),
                      arabic: ar,
                    ),
                    data: (page) => _PublicTimes(
                      key: ValueKey(clinic.slug),
                      clinic: clinic,
                      initial: page,
                    ),
                  ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PublicTimes extends ConsumerStatefulWidget {
  const _PublicTimes({required this.clinic, required this.initial, super.key});
  final PublicClinic clinic;
  final PublicSlotPage initial;
  @override
  ConsumerState<_PublicTimes> createState() => _PublicTimesState();
}

class _PublicTimesState extends ConsumerState<_PublicTimes> {
  late List<PublicSlot> _slots = List.of(widget.initial.slots);
  late String? _next = widget.initial.nextAfter;
  CancelToken? _request;
  bool _busy = false, _failed = false;
  String t(String en, String ar) =>
      ref.read(appLanguageProvider) == 'ar' ? ar : en;
  @override
  void dispose() {
    _request?.cancel();
    super.dispose();
  }

  Future<void> _more() async {
    if (_busy || _next == null) return;
    setState(() {
      _busy = true;
      _failed = false;
    });
    final cancel = CancelToken();
    _request = cancel;
    final finish = startNativeLoad(
      ref,
      UsageEventScreenEnum.clinicAvailability,
    );
    try {
      final page =
          (await ref
                  .read(publicAvailabilityApiProvider)
                  .listPublicSlots(
                    slug: widget.clinic.slug,
                    after: _next,
                    limit: 20,
                    cancelToken: cancel,
                  ))
              .data;
      if (page == null) throw const FormatException('missing_availability');
      finish(UsageEventOutcomeEnum.success);
      if (mounted && !cancel.isCancelled) {
        setState(() {
          _slots.addAll(
            page.slots.where(
              (slot) => !_slots.any((item) => item.id == slot.id),
            ),
          );
          _next = page.nextAfter;
        });
      }
    } catch (error) {
      finish(nativeOutcome(error));
      if (mounted && !cancel.isCancelled) {
        setState(() {
          _failed = true;
          if (error is DioException && error.response?.statusCode == 404) {
            _slots = [];
            _next = null;
          }
        });
      }
    } finally {
      if (mounted && !cancel.isCancelled) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ar = ref.watch(appLanguageProvider) == 'ar';
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
      children: [
        Text(
          t('Available appointment times', 'أوقات المواعيد المتاحة'),
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        Text(widget.clinic.timezone, textDirection: TextDirection.ltr),
        const SizedBox(height: 16),
        if (_busy) const LinearProgressIndicator(),
        if (_failed)
          Text(
            t(
              'Appointment times could not be loaded. Please try again.',
              'تعذر تحميل أوقات المواعيد. حاول مرة أخرى.',
            ),
          ),
        if (_slots.isEmpty && !_failed)
          Text(
            t(
              'No appointment times are available yet.',
              'لا توجد أوقات مواعيد متاحة بعد.',
            ),
          ),
        for (final slot in _slots)
          NativeSlotCard(
            slot: slot,
            zone: widget.clinic.timezone,
            arabic: ar,
            book: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                settings: const RouteSettings(name: "booking"),
                builder: (_) => NativeBookingScreen(
                  slug: widget.clinic.slug,
                  slotId: slot.id,
                ),
              ),
            ),
          ),
        if (_next != null)
          OutlinedButton(
            onPressed: _busy ? null : _more,
            child: Text(t('Show more times', 'عرض المزيد من الأوقات')),
          ),
        TextButton(
          onPressed: _busy
              ? null
              : () => ref.invalidate(publicSlotsProvider(widget.clinic.slug)),
          child: Text(t('Refresh times', 'تحديث الأوقات')),
        ),
      ],
    );
  }
}

class _AvailabilityError extends StatelessWidget {
  const _AvailabilityError({
    required this.message,
    required this.retry,
    required this.arabic,
  });
  final String message;
  final VoidCallback retry;
  final bool arabic;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(24),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(message),
        const SizedBox(height: 16),
        OutlinedButton(
          onPressed: retry,
          child: Text(arabic ? 'حاول مرة أخرى' : 'Try again'),
        ),
      ],
    ),
  );
}
