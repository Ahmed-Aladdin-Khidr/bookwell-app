import 'package:bookwell/app_policy.dart';
import 'package:bookwell/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final language in ['en', 'ar']) {
    testWidgets('connection recovery fits small $language screens', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      var retries = 0;
      final copy = AppCopy(language);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MediaQuery(
              data: const MediaQueryData(textScaler: TextScaler.linear(2)),
              child: Directionality(
                textDirection: copy.arabic
                    ? TextDirection.rtl
                    : TextDirection.ltr,
                child: ConnectionPanel(
                  copy: copy,
                  onRetry: () => retries++,
                  onBrowser: () {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.ensureVisible(find.text(copy.retry));
      await tester.tap(find.text(copy.retry));
      expect(retries, 1);
      expect(tester.takeException(), isNull);
    });
  }
}
