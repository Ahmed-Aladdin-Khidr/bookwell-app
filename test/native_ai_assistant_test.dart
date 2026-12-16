import 'dart:async';
import 'package:bookwell/features/ai/data/ai_gateway.dart';
import 'package:bookwell/features/ai/presentation/native_ai_assistant_screen.dart';
import 'package:bookwell/core/branding/bookwell_brand.dart';
import 'package:bookwell_sdk/bookwell_sdk.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

AiBookingSelection booking({
  String slug = 'clinic-example',
  String slotId = 'synthetic-slot',
}) => AiBookingSelection(
  slug: slug,
  slotId: slotId,
  clinicName: 'Synthetic clinic',
  clinicNameAr: 'عيادة تجريبية',
  timezone: 'Africa/Cairo',
  slots: [
    PublicSlot(
      id: slotId,
      publicName: 'Synthetic clinician',
      publicNameAr: 'ممارس تجريبي',
      startsAt: 1800000000000,
      endsAt: 1800001800000,
      kind: PublicSlotKindEnum.clinic,
    ),
  ],
);

class FakeAiGateway implements AiGateway {
  String policy = 'policy_v1';
  int calls = 0;
  String? lastReplyLanguage;
  Completer<AiPresentation>? pending;
  AiPresentation next = booking();
  @override
  String get disclosureDigest => policy;
  @override
  AiProviderDisclosure get disclosure => AiProviderDisclosure.fromJson({
    'id': 'fixture_policy_01',
    'providerName': 'Synthetic provider $policy',
    'modelName': 'No real model',
    'mode': 'session_bridge',
    'dataSummary': 'Synthetic fixture only',
    'retentionSummary': 'No provider claim',
    'trainingSummary': 'Unverified fixture settings',
    'processingSummary': 'Local test',
    'policyUrls': ['https://example.org/fixture-policy'],
    'checkedAt': '2026-12-16',
  });
  @override
  Future<AiPresentation> submit(String text, {String? replyLanguage}) {
    lastReplyLanguage = replyLanguage;
    calls++;
    return pending?.future ?? Future.value(next);
  }

  @override
  Future<AiPresentation> chooseClinic(String slug) =>
      submit('clinic-selection');
}

Widget app(
  FakeAiGateway gateway,
  void Function(String, String) review, {
  bool ar = false,
}) => MaterialApp(
  theme: bookwellTheme(),
  locale: Locale(ar ? 'ar' : 'en'),
  supportedLocales: const [Locale('en'), Locale('ar')],
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  home: NativeAiAssistantScreen(
    gateway: gateway,
    ar: ar,
    onReviewBooking: review,
  ),
);
Future<void> send(WidgetTester tester) async {
  final field = find.byKey(const Key('ai-message'));
  await tester.scrollUntilVisible(
    field,
    200,
    scrollable: find
        .descendant(
          of: find.byType(ListView),
          matching: find.byType(Scrollable),
        )
        .first,
  );
  await tester.enterText(field, 'Synthetic request');
  final button = find.byKey(const Key('ai-send'));
  await tester.ensureVisible(button);
  await tester.pumpAndSettle();
  await tester.tap(button);
  await tester.pumpAndSettle();
}

void main() {
  for (final uiAr in [false, true]) {
    for (final answerAr in [false, true]) {
      testWidgets(
        'knowledge answer direction follows content, CTA follows UI: uiAr=$uiAr answerAr=$answerAr',
        (tester) async {
          final title = answerAr
              ? 'تثبيت Bookwell على آيفون'
              : 'Installing Bookwell on iPhone';
          final text = answerAr
              ? 'استخدم تطبيق الويب القابل للتثبيت على آيفون. نسخة iOS ليست إصدارًا عامًا.'
              : 'Use the installable web app on iPhone. Native iOS is not a public release.';
          final gateway = FakeAiGateway()
            ..next = AiKnowledgeAnswer(
              title: title,
              text: text,
              sourceUrl:
                  'https://github.com/Ahmed-Aladdin-Khidr/bookwell-app/blob/1cc69c56932984b9f17ec39a54aba347a52fdc79/README.md',
            );
          await tester.pumpWidget(app(gateway, (_, _) {}, ar: uiAr));
          await tester.pumpAndSettle();
          await send(tester);
          final direction = answerAr ? TextDirection.rtl : TextDirection.ltr;
          expect(
            tester.widget<Text>(find.text(title)).textDirection,
            direction,
          );
          expect(tester.widget<Text>(find.text(text)).textDirection, direction);
          expect(
            find.text(uiAr ? 'اقرأ المصدر' : 'Read the source'),
            findsOneWidget,
          );
          expect(gateway.calls, 1);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  testWidgets(
    'reject dismisses a filled proposal with no provider or navigation call',
    (tester) async {
      final g = FakeAiGateway();
      final opened = <String>[];
      await tester.pumpWidget(app(g, (slug, id) => opened.add('$slug/$id')));
      await tester.pumpAndSettle();
      await send(tester);
      expect(find.text('Synthetic clinic'), findsOneWidget);
      final reject = find.byKey(const Key('ai-reject-suggestion'));
      await tester.ensureVisible(reject);
      await tester.pumpAndSettle();
      await tester.tap(reject);
      await tester.pumpAndSettle();
      expect(opened, isEmpty);
      expect(g.calls, 1);
      expect(find.byKey(const Key('ai-accept-suggestion')), findsNothing);
    },
  );
  testWidgets(
    'editing a prefilled time is local; accept passes the edited time once',
    (tester) async {
      final first = booking();
      final second = PublicSlot(
        id: 'edited-slot',
        publicName: 'Second clinician',
        publicNameAr: 'ممارس آخر',
        startsAt: 1800003600000,
        endsAt: 1800005400000,
        kind: PublicSlotKindEnum.clinic,
      );
      final g = FakeAiGateway()
        ..next = AiBookingSelection(
          slug: first.slug,
          slotId: first.slotId,
          clinicName: first.clinicName,
          clinicNameAr: first.clinicNameAr,
          timezone: first.timezone,
          slots: [...first.slots, second],
        );
      final opened = <String>[];
      await tester.pumpWidget(app(g, (slug, id) => opened.add('$slug/$id')));
      await tester.pumpAndSettle();
      await send(tester);
      final edit = find.byKey(const Key('ai-edit-times'));
      await tester.ensureVisible(edit);
      await tester.pumpAndSettle();
      await tester.tap(edit);
      await tester.pumpAndSettle();
      final option = find.byKey(const Key('ai-slot-option-edited-slot'));
      await tester.ensureVisible(option);
      await tester.pumpAndSettle();
      await tester.tap(option);
      await tester.pumpAndSettle();
      expect(opened, isEmpty);
      expect(g.calls, 1);
      final accept = find.byKey(const Key('ai-accept-suggestion'));
      await tester.ensureVisible(accept);
      await tester.pumpAndSettle();
      await tester.tap(accept);
      await tester.pumpAndSettle();
      expect(opened, ['clinic-example/edited-slot']);
      expect(find.byKey(const Key('ai-accept-suggestion')), findsNothing);
    },
  );
  testWidgets('invalid or withdrawn prefilled option cannot be applied', (
    tester,
  ) async {
    final initial = booking();
    final g = FakeAiGateway()
      ..next = AiBookingSelection(
        slug: initial.slug,
        slotId: 'not-in-current-options',
        clinicName: initial.clinicName,
        clinicNameAr: initial.clinicNameAr,
        timezone: initial.timezone,
        slots: initial.slots,
      );
    await tester.pumpWidget(app(g, (_, _) => fail('Unexpected navigation')));
    await tester.pumpAndSettle();
    await send(tester);
    final accept = find.byKey(const Key('ai-accept-suggestion'));
    expect(tester.widget<FilledButton>(accept).onPressed, isNull);
  });

  for (final ar in [false, true]) {
    final reply = ar ? 'en' : 'ar';
    testWidgets(
      'result review CTA follows UI ${ar ? 'ar' : 'en'} with opposite reply language',
      (tester) async {
        final g = FakeAiGateway();
        await tester.pumpWidget(app(g, (_, _) {}, ar: ar));
        await tester.pumpAndSettle();
        final languageChoice = find.byKey(Key('ai-reply-$reply'));
        await tester.ensureVisible(languageChoice);
        await tester.pumpAndSettle();
        await tester.tap(languageChoice);
        await tester.pumpAndSettle();
        await send(tester);
        expect(g.lastReplyLanguage, reply);
        final cta = find.byKey(const Key('ai-accept-suggestion'));
        await tester.ensureVisible(cta);
        await tester.pumpAndSettle();
        expect(
          find.text(ar ? 'قبول الاقتراح' : 'Accept suggestion'),
          findsOneWidget,
        );
        expect(
          find.text(ar ? 'Accept suggestion' : 'قبول الاقتراح'),
          findsNothing,
        );
        expect(
          Directionality.of(tester.element(cta)),
          ar ? TextDirection.rtl : TextDirection.ltr,
        );
      },
    );
    testWidgets(
      'slot card and missing-field prompt follow UI ${ar ? 'ar' : 'en'} with opposite reply language',
      (tester) async {
        final g = FakeAiGateway()
          ..next = AiSlotChoices(
            slug: 'synthetic-clinic',
            timezone: 'Africa/Cairo',
            page: PublicSlotPage(
              nextAfter: null,
              slots: [
                PublicSlot(
                  id: 'synthetic-slot',
                  publicName: 'Synthetic clinician',
                  publicNameAr: 'ممارس تجريبي',
                  startsAt: 1800000000000,
                  endsAt: 1800001800000,
                  kind: PublicSlotKindEnum.clinic,
                ),
              ],
            ),
          );
        await tester.pumpWidget(app(g, (_, _) {}, ar: ar));
        await tester.pumpAndSettle();
        final choice = find.byKey(Key('ai-reply-$reply'));
        await tester.ensureVisible(choice);
        await tester.pumpAndSettle();
        await tester.tap(choice);
        await tester.pumpAndSettle();
        await send(tester);
        final label = find.text(ar ? 'قبول الاقتراح' : 'Accept suggestion');
        await tester.ensureVisible(label);
        await tester.pumpAndSettle();
        expect(label, findsOneWidget);
        expect(
          find.text(ar ? 'ممارس تجريبي' : 'Synthetic clinician'),
          findsOneWidget,
        );
        expect(
          find.text(ar ? 'Accept suggestion' : 'قبول الاقتراح'),
          findsNothing,
        );
        g.next = const AiMissingField(AiMissingFieldKind.time);
        await send(tester);
        expect(
          find.text(ar ? 'ما الوقت المناسب؟' : 'What time works for you?'),
          findsOneWidget,
        );
        expect(g.lastReplyLanguage, reply);
        expect(tester.takeException(), isNull);
      },
    );
  }
  testWidgets(
    'pending result uses current UI language after app language changes',
    (tester) async {
      final g = FakeAiGateway()..pending = Completer<AiPresentation>();
      await tester.pumpWidget(app(g, (_, _) {}));
      await tester.pumpAndSettle();
      await send(tester);
      await tester.pumpWidget(app(g, (_, _) {}, ar: true));
      await tester.pumpAndSettle();
      g.pending!.complete(g.next);
      await tester.pumpAndSettle();
      final cta = find.byKey(const Key('ai-accept-suggestion'));
      await tester.ensureVisible(cta);
      await tester.pumpAndSettle();
      expect(find.text('قبول الاقتراح'), findsOneWidget);
      expect(find.text('Accept suggestion'), findsNothing);
      expect(Directionality.of(tester.element(cta)), TextDirection.rtl);
    },
  );

  testWidgets(
    'reply preference is sent separately without switching English UI',
    (tester) async {
      final g = FakeAiGateway();
      await tester.pumpWidget(app(g, (_, _) {}));
      await tester.pumpAndSettle();
      final choice = find.byKey(const Key('ai-reply-ar'));
      await tester.ensureVisible(choice);
      await tester.pumpAndSettle();
      await tester.tap(choice);
      await tester.pumpAndSettle();
      await send(tester);
      expect(g.lastReplyLanguage, 'ar');
      await tester.scrollUntilVisible(
        find.byKey(const Key('ai-message')),
        200,
        scrollable: find
            .descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.pumpAndSettle();
      expect(find.text('What do you need?'), findsOneWidget);
    },
  );

  testWidgets(
    'provider disclosure precedes input and booking proposal never auto-navigates',
    (tester) async {
      final g = FakeAiGateway();
      final opened = <String>[];
      await tester.pumpWidget(app(g, (slug, id) => opened.add('$slug/$id')));
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(find.byKey(const Key('ai-provider'))).dy,
        lessThan(tester.getTopLeft(find.byKey(const Key('ai-message'))).dy),
      );
      await send(tester);
      expect(g.calls, 1);
      expect(opened, isEmpty);
      final review = find.byKey(const Key('ai-accept-suggestion'));
      await tester.ensureVisible(review);
      await tester.pumpAndSettle();
      await tester.tap(review);
      expect(opened, ['clinic-example/synthetic-slot']);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'changed disclosure blocks transmission and displays current provider',
    (tester) async {
      final g = FakeAiGateway();
      await tester.pumpWidget(app(g, (_, _) {}));
      await tester.pumpAndSettle();
      g.policy = 'policy_v2';
      await send(tester);
      expect(g.calls, 0);
      expect(find.textContaining('privacy details changed'), findsOneWidget);
      expect(find.text('Synthetic provider policy_v2'), findsOneWidget);
    },
  );
  testWidgets(
    'pending request disables repeat send and old gateway result is discarded after identity swap',
    (tester) async {
      final g = FakeAiGateway()..pending = Completer<AiPresentation>();
      await tester.pumpWidget(app(g, (_, _) {}));
      await tester.pumpAndSettle();
      await send(tester);
      expect(
        tester.widget<FilledButton>(find.byKey(const Key('ai-send'))).onPressed,
        isNull,
      );
      expect(g.calls, 1);
      final next = FakeAiGateway();
      await tester.pumpWidget(app(next, (_, _) {}));
      await tester.pumpAndSettle();
      g.pending!.complete(booking(slug: 'stale-clinic', slotId: 'stale-slot'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('ai-accept-suggestion')), findsNothing);
      expect(find.text('Synthetic provider policy_v1'), findsOneWidget);
    },
  );
  testWidgets(
    'late result after provider change is discarded and no action rendered',
    (tester) async {
      final g = FakeAiGateway()..pending = Completer<AiPresentation>();
      await tester.pumpWidget(app(g, (_, _) {}));
      await tester.pumpAndSettle();
      await send(tester);
      g.policy = 'policy_v2';
      g.pending!.complete(g.next);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('ai-accept-suggestion')), findsNothing);
      expect(find.textContaining('Provider details changed'), findsOneWidget);
    },
  );
  testWidgets(
    'Arabic narrow screen and enlarged text render the prompt without overflow',
    (tester) async {
      tester.view.physicalSize = const Size(360, 844);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 1.8;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        tester.platformDispatcher.clearTextScaleFactorTestValue();
      });
      final g = FakeAiGateway()
        ..next = const AiMissingField(AiMissingFieldKind.time);
      await tester.pumpWidget(app(g, (_, _) {}, ar: true));
      await tester.pumpAndSettle();
      await send(tester);
      expect(find.text('ما الوقت المناسب؟'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('Arabic usage limit stays visible without retrying or applying', (
    tester,
  ) async {
    final g = FakeAiGateway()..pending = Completer<AiPresentation>();
    var opened = 0;
    await tester.pumpWidget(app(g, (_, _) => opened++, ar: true));
    await tester.pumpAndSettle();
    await send(tester);
    g.pending!.completeError(const AiUsageLimited());
    await tester.pumpAndSettle();
    expect(
      find.textContaining('تم بلوغ حد استخدام الذكاء الاصطناعي'),
      findsOneWidget,
    );
    expect(g.calls, 1);
    expect(opened, 0);
  });
}
