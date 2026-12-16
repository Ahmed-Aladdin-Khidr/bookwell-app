import 'dart:async';
import 'package:bookwell/features/directory/presentation/native_clinic_link_panel.dart';
import 'package:bookwell/core/branding/bookwell_brand.dart';
import 'package:bookwell_sdk/bookwell_sdk.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const slug = 'clinic-11111111-1111-4111-8111-111111111111';
PublicClinic clinic() => PublicClinic.fromJson({
  'clinicId': 1,
  'slug': slug,
  'timezone': 'Africa/Cairo',
  'profile': {
    'name': 'Synthetic clinic',
    'nameAr': 'عيادة تجريبية',
    'specialty': 'General',
    'specialtyAr': 'عام',
    'location': 'Synthetic city',
    'locationAr': 'مدينة تجريبية',
    'description': '',
    'descriptionAr': '',
    'publicPhone': '',
    'publicEmail': '',
  },
});
Widget app({
  required Future<PublicClinic> Function() load,
  required bool Function() allowed,
  bool ar = false,
}) => MaterialApp(
  theme: bookwellTheme(),
  home: Scaffold(
    body: NativeClinicLinkPanel(
      slug: slug,
      ar: ar,
      canCopy: allowed,
      loadPublished: load,
    ),
  ),
);
Future<void> copy(WidgetTester t) async {
  await t.tap(find.byKey(const Key('copy-clinic-link')));
  await t.pumpAndSettle();
}

void main() {
  final copied = <String>[];
  setUp(() {
    copied.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            copied.add((call.arguments as Map)['text'] as String);
          }
          return null;
        });
  });
  tearDown(
    () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null),
  );
  test(
    'canonical link targets the exact public clinic in EN and AR without private identifiers or UTM claims',
    () {
      expect(
        clinicPublicLink(slug, arabic: false).toString(),
        'https://app.bookwell.aladdinpop.com/app/clinics/$slug/',
      );
      expect(
        clinicPublicLink(slug, arabic: true).toString(),
        'https://app.bookwell.aladdinpop.com/ar/app/clinics/$slug/',
      );
      for (final bad in [
        '../other',
        'https://example.org',
        'clinic-123?patient=private',
      ]) {
        expect(
          () => clinicPublicLink(bad, arabic: false),
          throwsFormatException,
        );
      }
    },
  );
  testWidgets('copy requires a successful fresh published-profile lookup', (
    tester,
  ) async {
    var reads = 0;
    await tester.pumpWidget(
      app(
        load: () async {
          reads++;
          return clinic();
        },
        allowed: () => true,
      ),
    );
    await copy(tester);
    expect(reads, 1);
    expect(copied, [clinicPublicLink(slug, arabic: false).toString()]);
    expect(find.textContaining('Clinic link copied'), findsOneWidget);
  });
  testWidgets('unpublished or paused public-profile failure copies nothing', (
    tester,
  ) async {
    await tester.pumpWidget(
      app(
        load: () async => throw StateError('not_public'),
        allowed: () => true,
      ),
    );
    await copy(tester);
    expect(copied, isEmpty);
    expect(find.textContaining('could not be verified'), findsOneWidget);
  });
  testWidgets('identity loss during the fresh check prevents copying', (
    tester,
  ) async {
    final pending = Completer<PublicClinic>();
    var allowed = true;
    await tester.pumpWidget(
      app(load: () => pending.future, allowed: () => allowed),
    );
    await tester.tap(find.byKey(const Key('copy-clinic-link')));
    await tester.pump();
    allowed = false;
    pending.complete(clinic());
    await tester.pumpAndSettle();
    expect(copied, isEmpty);
  });
  testWidgets('Arabic action copies the Arabic clinic destination', (
    tester,
  ) async {
    await tester.pumpWidget(
      app(load: () async => clinic(), allowed: () => true, ar: true),
    );
    await copy(tester);
    expect(copied, [clinicPublicLink(slug, arabic: true).toString()]);
    expect(tester.takeException(), isNull);
  });
}
