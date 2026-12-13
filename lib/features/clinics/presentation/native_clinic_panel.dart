import '../../calendly/presentation/native_calendly_screen.dart';
import '../../queue/presentation/native_staff_queue_screen.dart';
import '../../reception/presentation/native_reception_screen.dart';
import '../../availability/presentation/native_availability_screen.dart';
import '../../../core/analytics/native_usage_actions.dart';
import '../../directory/presentation/native_publication_screen.dart';
import '../../staff/presentation/native_team_screen.dart';
import 'dart:convert';
import 'dart:math';
import 'package:bookwell_sdk/bookwell_sdk.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/i18n/app_language.dart';
import '../../../core/network/api_providers.dart';

class NativeClinicPanel extends ConsumerStatefulWidget {
  const NativeClinicPanel({
    super.key,
    required this.uid,
    required this.accountId,
    required this.clinics,
  });
  final String uid;
  final int accountId;
  final List<ClinicMembership> clinics;
  @override
  ConsumerState<NativeClinicPanel> createState() => _NativeClinicPanelState();
}

class _NativeClinicPanelState extends ConsumerState<NativeClinicPanel> {
  final _form = GlobalKey<FormState>(),
      _name = TextEditingController(),
      _zone = TextEditingController(text: 'UTC');
  final _created = <ClinicMembership>[];
  ClinicCreate? _pending;
  CancelToken? _request;
  bool _busy = false;
  bool? _saved;
  String text(String en, String ar) =>
      ref.read(appLanguageProvider) == 'ar' ? ar : en;
  @override
  void dispose() {
    _request?.cancel();
    _name.dispose();
    _zone.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    if (_busy) return;
    final finish = startNativeAction(
      ref,
      UsageEventScreenEnum.clinicSetup,
      UsageEventActionEnum.createClinic,
    );
    if (!_form.currentState!.validate()) {
      finish(UsageEventOutcomeEnum.validation);
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    final name = _name.text.trim(), zone = _zone.text.trim();
    if (_pending == null ||
        _pending!.name != name ||
        _pending!.timezone != zone) {
      final random = Random.secure();
      _pending = ClinicCreate(
        name: name,
        timezone: zone,
        requestId: base64UrlEncode(
          List<int>.generate(24, (_) => random.nextInt(256)),
        ),
      );
    }
    setState(() {
      _busy = true;
      _saved = null;
    });
    final request = CancelToken();
    _request = request;
    try {
      final response = await ref
          .read(clinicApiProvider(widget.uid))
          .getClinicsApi()
          .createClinic(clinicCreate: _pending!, cancelToken: request);
      final clinic = response.data;
      if (clinic == null) throw const FormatException('missing_clinic');
      finish(UsageEventOutcomeEnum.success);
      if (mounted) {
        setState(() {
          if (!_created.any((item) => item.clinicId == clinic.clinicId)) {
            _created.add(clinic);
          }
          _pending = null;
          _name.clear();
          _saved = true;
        });
      }
    } catch (error) {
      finish(nativeOutcome(error));
      if (mounted) setState(() => _saved = false);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(appLanguageProvider);
    ref.watch(clinicApiProvider(widget.uid));
    final clinics = {
      for (final item in [...widget.clinics, ..._created]) item.clinicId: item,
    }.values;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            text('Your clinics', 'عياداتك'),
            style: Theme.of(context).textTheme.titleLarge,
          ),
        ),
        const SizedBox(height: 12),
        if (clinics.isEmpty)
          Text(
            text(
              'Set up a private workspace for your clinic.',
              'أنشئ مساحة عمل خاصة لعيادتك.',
            ),
          ),
        for (final clinic in clinics)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    clinic.name,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  Text(
                    clinic.isOwner
                        ? text('Owner', 'المالك')
                        : switch (clinic.role) {
                            ClinicMembershipRoleEnum.practitioner ||
                            ClinicMembershipRoleEnum.dentist => text(
                              'Practitioner',
                              'ممارس صحي',
                            ),
                            ClinicMembershipRoleEnum.receptionist => text(
                              'Receptionist',
                              'موظف الاستقبال',
                            ),
                            ClinicMembershipRoleEnum.patient => text(
                              'Patient',
                              'مريض',
                            ),
                          },
                  ),
                  Text(clinic.timezone, textDirection: TextDirection.ltr),
                  if (clinic.isOwner ||
                      clinic.role != ClinicMembershipRoleEnum.patient)
                    OutlinedButton(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          settings: const RouteSettings(name: 'availability'),
                          builder: (_) => NativeAvailabilityScreen(
                            uid: widget.uid,
                            clinic: clinic,
                            accountId: widget.accountId,
                          ),
                        ),
                      ),
                      child: Text(text('Appointment times', 'أوقات المواعيد')),
                    ),
                  if (clinic.isOwner ||
                      clinic.role != ClinicMembershipRoleEnum.patient)
                    OutlinedButton(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          settings: const RouteSettings(name: 'reception'),
                          builder: (_) => NativeReceptionScreen(
                            uid: widget.uid,
                            clinic: clinic,
                          ),
                        ),
                      ),
                      child: Text(
                        text('Clinic appointments', 'مواعيد العيادة'),
                      ),
                    ),
                  if (clinic.isOwner ||
                      clinic.role != ClinicMembershipRoleEnum.patient)
                    OutlinedButton(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          settings: const RouteSettings(name: 'staff_queue'),
                          builder: (_) => NativeStaffQueueScreen(
                            uid: widget.uid,
                            clinic: clinic,
                          ),
                        ),
                      ),
                      child: Text(
                        text('Live clinic desk', 'مكتب العيادة المباشر'),
                      ),
                    ),
                  if ([
                    ClinicMembershipRoleEnum.practitioner,
                    ClinicMembershipRoleEnum.dentist,
                  ].contains(clinic.role))
                    OutlinedButton(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          settings: const RouteSettings(name: 'calendly'),
                          builder: (_) => NativeCalendlyScreen(
                            uid: widget.uid,
                            clinicId: clinic.clinicId,
                          ),
                        ),
                      ),
                      child: Text(
                        text(
                          'Your Calendly connection',
                          'ربط حسابك في Calendly',
                        ),
                      ),
                    ),
                  if (clinic.isOwner)
                    OutlinedButton(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          settings: const RouteSettings(name: 'team'),
                          builder: (_) => NativeTeamScreen(
                            uid: widget.uid,
                            clinicId: clinic.clinicId,
                            clinicName: clinic.name,
                          ),
                        ),
                      ),
                      child: Text(text('Manage team', 'إدارة الفريق')),
                    ),
                  if (clinic.isOwner)
                    OutlinedButton(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          settings: const RouteSettings(name: 'publication'),
                          builder: (_) => NativePublicationScreen(
                            uid: widget.uid,
                            clinicId: clinic.clinicId,
                            slug: clinic.slug,
                          ),
                        ),
                      ),
                      child: Text(
                        text('Public clinic profile', 'الملف العام للعيادة'),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: Text(text('Create a clinic', 'إنشاء عيادة')),
          children: [
            Form(
              key: _form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextFormField(
                    controller: _name,
                    enabled: !_busy,
                    maxLength: 100,
                    decoration: InputDecoration(
                      labelText: text('Clinic name', 'اسم العيادة'),
                    ),
                    validator: (value) => (value?.trim().runes.length ?? 0) < 2
                        ? text('Enter your clinic name.', 'أدخل اسم العيادة.')
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _zone,
                    enabled: !_busy,
                    maxLength: 64,
                    textDirection: TextDirection.ltr,
                    autocorrect: false,
                    decoration: InputDecoration(
                      labelText: text(
                        'Clinic time zone',
                        'المنطقة الزمنية للعيادة',
                      ),
                      helperText: text(
                        'For example, Africa/Cairo. Appointments use this time zone.',
                        'مثال: Africa/Cairo. تستخدم المواعيد هذه المنطقة الزمنية.',
                      ),
                      helperMaxLines: 4,
                    ),
                    validator: (value) => (value?.trim().isEmpty ?? true)
                        ? text(
                            'Enter an IANA time zone.',
                            'أدخل منطقة زمنية صحيحة.',
                          )
                        : null,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    text(
                      'New clinics are private. They do not appear in the public clinic directory.',
                      'العيادات الجديدة خاصة ولا تظهر في دليل العيادات العام.',
                    ),
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: _busy ? null : _create,
                    child: Text(
                      _busy
                          ? text('Creating…', 'جارٍ الإنشاء…')
                          : text('Create a clinic', 'إنشاء عيادة'),
                    ),
                  ),
                  if (_saved != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Semantics(
                        liveRegion: true,
                        child: Text(
                          _saved!
                              ? text(
                                  'Clinic created. Your workspace is private.',
                                  'تم إنشاء العيادة. مساحة عملك خاصة.',
                                )
                              : text(
                                  'Your clinic could not be created. Please try again.',
                                  'تعذر إنشاء العيادة. حاول مرة أخرى.',
                                ),
                        ),
                      ),
                    ),
                  const SizedBox(height: 20),
                ],
              ),
            ),
          ],
        ),
        const Divider(height: 32),
      ],
    );
  }
}
