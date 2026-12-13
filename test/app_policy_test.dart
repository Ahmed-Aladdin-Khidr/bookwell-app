import 'package:bookwell/app_policy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('identity bridge accepts only the exact HTTPS app origin and paths', () {
    expect(
      AppPolicy.isPrivate(
        Uri.parse('https://app.bookwell.aladdinpop.com/app/'),
      ),
      isTrue,
    );
    expect(
      AppPolicy.isPrivate(
        Uri.parse('https://app.bookwell.aladdinpop.com/ar/app/?clinic=2'),
      ),
      isTrue,
    );
    for (final url in [
      'http://app.bookwell.aladdinpop.com/app/',
      'https://app.bookwell.aladdinpop.com.attacker.test/app/',
      'https://attacker@app.bookwell.aladdinpop.com/app/',
      'https://app.bookwell.aladdinpop.com:8443/app/',
      'https://app.bookwell.aladdinpop.com/wp-admin/',
      'https://booking.aladdinpop.com/app/',
      'https://app.booking.aladdinpop.com/app/',
      'javascript:alert(1)',
      'file:///app/',
    ]) {
      expect(AppPolicy.isPrivate(Uri.parse(url)), isFalse, reason: url);
    }
  });
  test('language changes preserve secure routes', () {
    expect(AppPolicy.start('ar').path, '/ar/app/');
    expect(AppPolicy.start('en').path, '/app/');
    expect(AppCopy('ar').retry, 'حاول مرة أخرى');
  });
  test('external navigation rejects executable and cleartext URLs', () {
    for (final url in [
      'javascript:alert(1)',
      'data:text/html,test',
      'file:///tmp/test',
      'http://example.com',
    ]) {
      expect(AppPolicy.canOpenExternally(Uri.parse(url)), isFalse);
    }
    expect(
      AppPolicy.canOpenExternally(Uri.parse('https://aladdinpop.com')),
      isTrue,
    );
  });
}
