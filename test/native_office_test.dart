import 'dart:async';
import 'package:bookwell/features/office/data/office_gateway.dart';
import 'package:bookwell/features/office/domain/office_models.dart';
import 'package:bookwell/features/office/presentation/native_office_screen.dart';
import 'package:bookwell/features/office/presentation/office_booking_form.dart';
import 'package:bookwell/features/profile/data/account_provider.dart';
import 'package:bookwell/features/auth/data/auth_providers.dart';
import 'package:bookwell/features/auth/data/auth_gateway.dart';
import 'package:bookwell/features/reception/data/clinic_day.dart';
import 'package:bookwell/features/notifications/data/notification_providers.dart';
import 'package:bookwell/core/polling/native_foreground_poller.dart';
import 'package:bookwell/core/i18n/app_language.dart';
import 'package:bookwell_sdk/bookwell_sdk.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'native_directory_test.dart' show DirectoryLanguage;
import 'support/account_fixture.dart';

const recordId = '11111111-1111-4111-8111-111111111111';
const slotId = '22222222-2222-4222-8222-222222222222';
ClinicMembership clinic({bool owner = false}) => ClinicMembership.fromJson({
  'clinicId': 7,
  'name': 'Synthetic clinic',
  'slug': 'clinic-$recordId',
  'timezone': 'Africa/Cairo',
  'role': 'receptionist',
  'isOwner': owner,
});

class DeskFake implements OfficeGateway {
  DeskFake() {
    final today = currentClinicDay('Africa/Cairo'),
        stamp = clinicDayWindow(today, 'Africa/Cairo').from + 12 * 3600000;
    row = DeskRecord(
      source: DeskSource.patient,
      id: recordId,
      slotId: slotId,
      name: 'Synthetic Patient',
      phone: '+12025550100',
      startsAt: stamp,
      endsAt: stamp + 1800000,
      status: 'scheduled',
      clinician: 'Synthetic doctor',
    );
    data = OfficeDeskData(
      records: [row],
      slots: [
        ManagedSlot.fromJson({
          'id': slotId,
          'publicName': 'Synthetic doctor',
          'publicNameAr': '',
          'startsAt': stamp,
          'endsAt': stamp + 1800000,
          'kind': 'clinic',
          'practitionerId': 9,
          'status': 'booked',
        }),
      ],
      present: [],
      queue: ClinicQueue.fromJson({
        'clinicDay': today,
        'waiting': 0,
        'inConsultation': 0,
        'generatedAt': stamp,
        'refreshAfterSeconds': 15,
      }),
      policy: 'managed',
      revision: 1,
    );
  }
  late DeskRecord row;
  late OfficeDeskData data;
  final drafts = <OfficeDraft>[];
  final actions = <({DeskAction action, String? phone, String? name})>[];
  int moves = 0, loads = 0;
  bool deny = false;
  @override
  Future<OfficeDeskData> load(
    ClinicDayWindow range,
    CancelToken cancel, {
    int appointmentPages = 1,
    int slotPages = 1,
    int queuePages = 1,
  }) async {
    loads++;
    if (deny) {
      throw DioException(
        requestOptions: RequestOptions(path: '/local-test'),
        response: Response(
          requestOptions: RequestOptions(path: '/local-test'),
          statusCode: 403,
        ),
      );
    }
    return data;
  }

  @override
  Future<DeskLookup> lookup(String phone, CancelToken cancel) async =>
      DeskLookup([row]);
  @override
  Future<void> create(OfficeDraft draft, CancelToken cancel) async {
    drafts.add(draft);
  }

  @override
  Future<void> act(
    DeskRecord row,
    DeskAction action,
    String requestId,
    CancelToken cancel, {
    String? phone,
    String? patientName,
  }) async {
    actions.add((action: action, phone: phone, name: patientName));
  }

  @override
  Future<void> policy(
    String policy,
    int revision,
    String requestId,
    CancelToken cancel,
  ) async {}
  @override
  Future<void> next(
    DeskRecord row,
    int revision,
    String requestId,
    CancelToken cancel,
  ) async {
    moves++;
  }
}

void main() {
  Future<void> mount(
    WidgetTester tester,
    DeskFake fake, {
    String language = 'en',
    bool owner = false,
    Stream<AuthIdentity?>? identities,
  }) async {
    final c = clinic(owner: owner), account = syntheticAccount();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authIdentityProvider.overrideWith(
            (ref) =>
                identities ??
                Stream.value(
                  const AuthIdentity(uid: 'synthetic', verified: true),
                ),
          ),
          accountProvider('synthetic').overrideWith(
            (ref) async => Account(user: account.user, clinics: [c]),
          ),
          officeGatewayProvider((
            uid: 'synthetic',
            clinicId: 7,
          )).overrideWithValue(fake),
          appLanguageProvider.overrideWith(() => DirectoryLanguage(language)),
          notificationSummaryProvider('synthetic').overrideWith((ref) {
            final poller = NativeForegroundPoller<NativeNotificationSummary>(
              load: (_) async => NativeNotificationSummary(0, 1),
              begin: (_) => (_) {},
            );
            ref.onDispose(poller.dispose);
            poller.start();
            return poller;
          }),
        ],
        child: MaterialApp(
          locale: Locale(language),
          supportedLocales: const [Locale('en'), Locale('ar')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: NativeOfficeScreen(uid: 'synthetic', clinic: c),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    if (finder.evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        finder,
        200,
        scrollable: find.byType(Scrollable).first,
      );
    }
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  }

  testWidgets(
    'office arrival matches supplied Arabic digits and requires physical presence',
    (tester) async {
      final fake = DeskFake();
      await mount(tester, fake);
      await tap(tester, find.byKey(const ValueKey('office-arrive-$recordId')));
      await tap(tester, find.byKey(const Key('office-review-apply')));
      expect(fake.actions, isEmpty);
      await tester.enterText(
        find.byKey(const Key('office-review-phone')),
        '+١٢٠٢٥٥٥٠١٠٠',
      );
      tester.testTextInput.hide();
      await tester.pumpAndSettle();
      await tap(tester, find.byKey(const Key('office-review-ack')));
      await tap(tester, find.byKey(const Key('office-review-apply')));
      expect(fake.actions.single.action, DeskAction.arrive);
      expect(fake.actions.single.phone, '+12025550100');
      await close(tester);
    },
  );
  testWidgets(
    'manual replacement is reviewed and preserves canonical required contact',
    (tester) async {
      final fake = DeskFake();
      await mount(tester, fake);
      await tap(tester, find.byKey(const Key('office-add-appointment')));
      await tester.enterText(
        find.byKey(const Key('office-name')),
        'Walk-in Patient',
      );
      await tester.enterText(
        find.byKey(const Key('office-phone')),
        '+١٢٠٢٥٥٥٠١٠١',
      );
      tester.testTextInput.hide();
      await tester.pumpAndSettle();
      await tap(tester, find.byType(DropdownButtonFormField<String>));
      await tap(tester, find.textContaining('Review replacement').last);
      await tap(tester, find.byKey(const Key('office-present')));
      await tap(tester, find.byKey(const Key('office-review-booking')));
      expect(fake.drafts, isEmpty);
      await tap(tester, find.byKey(const Key('office-review-apply')));
      expect(fake.drafts, isEmpty);
      await tap(tester, find.byKey(const Key('office-review-ack')));
      await tap(tester, find.byKey(const Key('office-review-apply')));
      expect(fake.drafts.single.contact.name, 'Walk-in Patient');
      expect(fake.drafts.single.contact.phone, '+12025550101');
      expect(fake.drafts.single.previous!.id, recordId);
      expect(fake.drafts.single.present, isTrue);
      await close(tester);
    },
  );
  testWidgets(
    'advance confirmation is separate from arrival and an identity switch hides review contacts',
    (tester) async {
      final changes = StreamController<AuthIdentity?>.broadcast();
      final fake = DeskFake();
      await mount(
        tester,
        fake,
        identities: Stream.multi((sink) {
          sink.add(const AuthIdentity(uid: 'synthetic', verified: true));
          final sub = changes.stream.listen(sink.add);
          sink.onCancel = sub.cancel;
        }),
      );
      await tap(tester, find.byKey(const ValueKey('office-confirm-$recordId')));
      expect(find.byKey(const Key('office-review-phone')), findsNothing);
      await tap(tester, find.byKey(const Key('office-review-apply')));
      expect(fake.actions.single.action, DeskAction.confirm);
      await tap(tester, find.byKey(const ValueKey('office-confirm-$recordId')));
      changes.add(const AuthIdentity(uid: 'different', verified: true));
      await tester.pumpAndSettle();
      expect(find.text('Synthetic Patient'), findsNothing);
      expect(find.text('+12025550100'), findsNothing);
      expect(find.byKey(const Key('office-review-apply')), findsNothing);
      await close(tester);
      await changes.close();
    },
  );
  testWidgets('Arabic office desk and review fit320px enlarged text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final fake = DeskFake();
    await mount(tester, fake, language: 'ar');
    await tap(tester, find.byKey(const ValueKey('office-arrive-$recordId')));
    expect(find.text('راجع قبل التطبيق'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await close(tester);
  });
  testWidgets(
    'draft commands keep clinic-owned replacement separate from authentication',
    (tester) async {
      final fake = DeskFake();
      await mount(tester, fake);
      await tap(tester, find.byKey(const Key('office-add-appointment')));
      await tap(tester, find.byKey(const Key('office-review-booking')));
      expect(find.byKey(const Key('office-booking-error')), findsOneWidget);
      expect(fake.drafts, isEmpty);
      expect(find.byType(OfficeBookingForm), findsOneWidget);
      await close(tester);
    },
  );
  testWidgets('missing legacy contact is captured privately at arrival', (
    tester,
  ) async {
    final fake = DeskFake(), old = fake.row;
    fake.row = DeskRecord(
      source: old.source,
      id: old.id,
      slotId: old.slotId,
      name: '',
      phone: '',
      startsAt: old.startsAt,
      endsAt: old.endsAt,
      status: old.status,
      clinician: old.clinician,
    );
    fake.data = OfficeDeskData(
      records: [fake.row],
      slots: fake.data.slots,
      present: [],
      queue: fake.data.queue,
      policy: 'managed',
      revision: 1,
    );
    await mount(tester, fake);
    await tap(tester, find.byKey(const ValueKey('office-arrive-$recordId')));
    await tester.enterText(
      find.byKey(const Key('office-review-name')),
      'Legacy Desk Name',
    );
    await tester.enterText(
      find.byKey(const Key('office-review-phone')),
      '+١٢٠٢٥٥٥٠١٢٥',
    );
    tester.testTextInput.hide();
    await tester.pumpAndSettle();
    await tap(tester, find.byKey(const Key('office-review-ack')));
    await tap(tester, find.byKey(const Key('office-review-apply')));
    expect(fake.actions.single.name, 'Legacy Desk Name');
    expect(fake.actions.single.phone, '+12025550125');
    await close(tester);
  });
  testWidgets(
    'office assistants may move a present patient but cannot edit owner policy',
    (tester) async {
      final fake = DeskFake(), old = fake.row;
      final present = DeskRecord(
        source: DeskSource.office,
        id: old.id,
        slotId: old.slotId,
        name: old.name,
        phone: old.phone,
        startsAt: old.startsAt,
        endsAt: old.endsAt,
        status: 'checked_in',
        clinician: old.clinician,
        arrived: old.startsAt,
        confirmed: old.startsAt,
      );
      fake.data = OfficeDeskData(
        records: [],
        slots: [],
        present: [present],
        queue: fake.data.queue,
        policy: 'managed',
        revision: 5,
      );
      await mount(tester, fake);
      await tap(tester, find.byKey(const Key('office-queue-tab')));
      expect(find.byKey(const ValueKey('office-policy-managed')), findsNothing);
      expect(
        find.byKey(const ValueKey('office-consult-$recordId')),
        findsNothing,
      );
      await tap(tester, find.byKey(const ValueKey('office-next-$recordId')));
      expect(fake.moves, 0);
      await tap(tester, find.byKey(const Key('office-review-apply')));
      expect(fake.moves, 1);
      await close(tester);
    },
  );
}
