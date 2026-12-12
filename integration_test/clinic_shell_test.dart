import 'package:bookwell/main.dart' as app;
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:webview_flutter/webview_flutter.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'native shell loads live identity UI and switches Arabic without exposing recordings',
    (tester) async {
      app.main();
      await tester.pumpAndSettle();
      final controller = WebViewController.fromPlatform(
        tester
            .widget<WebViewWidget>(find.byType(WebViewWidget))
            .platform
            .params
            .controller,
      );
      Future<void> ready(String language) async {
        final deadline = DateTime.now().add(const Duration(seconds: 50));
        while (DateTime.now().isBefore(deadline)) {
          final value = await controller.runJavaScriptReturningResult(
            "document.documentElement.lang === '$language' && document.querySelector('#signin')?.disabled === false",
          );
          if (value.toString() == 'true') return;
          await tester.pump(const Duration(milliseconds: 300));
          await Future<void>.delayed(const Duration(milliseconds: 300));
        }
        fail('Live private sign-in UI did not become ready in $language');
      }

      final arabic = find.text('English').evaluate().isNotEmpty;
      await ready(arabic ? 'ar' : 'en');
      expect(
        await controller.runJavaScriptReturningResult(
          "document.querySelectorAll('input[type=password]').length > 0 && !!window.BookwellNative && document.querySelectorAll('script[src*=clarity],script[src*=googletagmanager]').length === 0 && document.documentElement.scrollWidth <= innerWidth",
        ),
        true,
      );
      if (!arabic) await tester.tap(find.text('العربية'));
      await tester.pumpAndSettle();
      await ready('ar');
      expect(
        await controller.runJavaScriptReturningResult(
          "document.documentElement.dir === 'rtl' && document.querySelector('h1').textContent.includes('عيادتك')",
        ),
        true,
      );
      await controller.runJavaScript(
        "[...document.querySelectorAll('summary')].find(e=>e.textContent.includes('نسيت كلمة المرور')).click()",
      );
      expect(
        await controller.runJavaScriptReturningResult(
          "[...document.querySelectorAll('details')].some(e=>e.open && e.textContent.includes('إرسال رابط إعادة التعيين'))",
        ),
        true,
      );
      // No credentials are entered, no real messages are sent and no account is created.
    },
  );
}
