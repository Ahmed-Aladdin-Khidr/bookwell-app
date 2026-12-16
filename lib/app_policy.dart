/// Shared navigation and identity boundaries for the native applications.
class AppPolicy {
  static const marketingHost = 'bookwell.aladdinpop.com';
  static const host = 'app.bookwell.aladdinpop.com';
  static const projectId = 'bookwell-77703';
  static bool isOwn(Uri uri) =>
      uri.scheme == 'https' &&
      uri.host == host &&
      uri.userInfo.isEmpty &&
      (!uri.hasPort || uri.port == 443);
  static bool isPrivate(Uri uri) =>
      isOwn(uri) && const ['/app/', '/ar/app/'].contains(uri.path);
  static Uri start(String language) =>
      Uri.https(host, language == 'ar' ? '/ar/app/' : '/app/');
  static bool canOpenExternally(Uri uri) =>
      uri.userInfo.isEmpty &&
      (uri.scheme == 'https' || uri.scheme == 'mailto' || uri.scheme == 'tel');
}

class AppCopy {
  const AppCopy(this.language);
  final String language;
  bool get arabic => language == 'ar';
  String text(String en, String ar) => arabic ? ar : en;
  String get retry => text('Try again', 'حاول مرة أخرى');
  String get browser => text('Open in browser', 'افتح في المتصفح');
  String get back => text('Back', 'رجوع');
  String get unavailable =>
      text('We couldn’t connect to Bookwell.', 'تعذّر الاتصال ببوكوِل.');
  String get reconnect => text(
    'Check your connection, then try again.',
    'تحقّق من اتصالك، ثم حاول مرة أخرى.',
  );
}
