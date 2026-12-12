import 'package:bookwell/main.dart' as app;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:webview_flutter/webview_flutter.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('native account forms load and switch Arabic without a webview', (
    tester,
  ) async {
    app.main();
    for (
      var attempt = 0;
      attempt < 60 && find.byType(TextFormField).evaluate().isEmpty;
      attempt++
    ) {
      await tester.pump(const Duration(milliseconds: 500));
      await Future<void>.delayed(const Duration(milliseconds: 500));
    }
    expect(find.byType(TextFormField), findsNWidgets(2));
    expect(find.byType(WebViewWidget), findsNothing);
    if (find.text('العربية').evaluate().isNotEmpty) {
      await tester.tap(find.text('العربية'));
      await tester.pumpAndSettle();
    }
    expect(find.text('المتابعة باستخدام Google'), findsOneWidget);
    final forgot = find.text('نسيت كلمة المرور؟');
    await tester.ensureVisible(forgot);
    await tester.tap(forgot);
    await tester.pumpAndSettle();
    expect(find.byType(TextFormField), findsOneWidget);
    expect(find.text('إرسال رابط الاستعادة'), findsOneWidget);
    expect(tester.takeException(), isNull);
    // Read-only UI check: no passwords, account creation or outgoing email.
  });
}
