import 'package:bookwell/core/branding/bookwell_brand.dart';
import 'package:bookwell/features/directory/presentation/native_clinic_link_panel.dart';
import 'package:bookwell_sdk/bookwell_sdk.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'actual native clipboard retains exact English and Arabic public clinic links',
    (tester) async {
      const slug = 'clinic-11111111-1111-4111-8111-111111111111';
      final clinic = PublicClinic.fromJson({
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
      for (final ar in [false, true]) {
        var reads = 0;
        await tester.pumpWidget(
          MaterialApp(
            key: ValueKey(ar),
            debugShowCheckedModeBanner: false,
            theme: bookwellTheme(),
            locale: Locale(ar ? 'ar' : 'en'),
            supportedLocales: const [Locale('en'), Locale('ar')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: Scaffold(
              appBar: AppBar(title: const BookwellBrand()),
              body: SafeArea(
                child: ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    const Text(
                      'Synthetic native clipboard acceptance — no live account/network',
                    ),
                    NativeClinicLinkPanel(
                      slug: slug,
                      ar: ar,
                      canCopy: () => true,
                      loadPublished: () async {
                        reads++;
                        return clinic;
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final button = find.byKey(const Key('copy-clinic-link'));
        await tester.ensureVisible(button);
        await tester.tap(button);
        final success = ar
            ? 'تم نسخ رابط العيادة. استخدمه في حملاتك.'
            : 'Clinic link copied. Use it in your campaigns.';
        for (var i = 0; i < 50 && find.text(success).evaluate().isEmpty; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(find.text(success), findsOneWidget);
        expect(reads, 1);
        // Real platform channel: no Clipboard/SystemChannels mock is installed.
        final copied = await Clipboard.getData(Clipboard.kTextPlain);
        expect(copied?.text, clinicPublicLink(slug, arabic: ar).toString());
        expect(tester.takeException(), isNull);
      }
    },
  );
}
