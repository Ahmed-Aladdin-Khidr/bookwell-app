import 'dart:convert';
import 'dart:typed_data';
import 'package:bookwell/core/branding/bookwell_brand.dart';
import 'package:bookwell/core/i18n/app_language.dart';
import 'package:bookwell/core/network/clinic_client.dart';
import 'package:bookwell/features/directory/data/directory_providers.dart';
import 'package:bookwell/features/directory/presentation/native_directory_screen.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const slug = 'clinic-11111111-1111-4111-8111-111111111111';

class DirectoryAdapter implements HttpClientAdapter {
  bool fail = false, empty = false, withdrawn = false;
  final requests = <RequestOptions>[];
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? stream,
    Future<void>? cancel,
  ) async {
    requests.add(options);
    final after = options.queryParameters['after'] ?? 0;
    final clinic = {
      'clinicId': after == 0 ? 1 : 2,
      'slug': slug,
      'name': after == 0 ? 'Synthetic clinic' : 'Second synthetic clinic',
      'nameAr': 'عيادة تجريبية',
      'specialty': 'General medicine',
      'specialtyAr': 'طب عام',
      'location': 'Synthetic city',
      'locationAr': 'مدينة تجريبية',
    };
    final status = fail
        ? 503
        : withdrawn && options.uri.path != '/v1/directory'
        ? 404
        : 200;
    final Object body = status != 200
        ? {'code': 'private-provider-detail', 'requestId': 'synthetic'}
        : options.uri.path == '/v1/directory'
        ? {
            'clinics': empty ? [] : [clinic],
            'nextAfter': empty || after != 0 ? null : 1,
          }
        : {
            'clinicId': 1,
            'slug': slug,
            'timezone': 'UTC',
            'profile': {
              'name': clinic['name'],
              'nameAr': clinic['nameAr'],
              'specialty': clinic['specialty'],
              'specialtyAr': clinic['specialtyAr'],
              'location': clinic['location'],
              'locationAr': clinic['locationAr'],
              'description': 'Synthetic public details',
              'descriptionAr': 'تفاصيل عامة تجريبية',
              'publicPhone': '',
              'publicEmail': '',
            },
          };
    return ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class DirectoryLanguage extends AppLanguage {
  DirectoryLanguage(this.language);
  final String language;
  @override
  String build() => language;
}

void main() {
  WidgetController.hitTestWarningShouldBeFatal = true;
  Future<void> settle(WidgetTester tester) async {
    await tester.pumpAndSettle();
    for (
      var i = 0;
      i < 60 && find.byType(CircularProgressIndicator).evaluate().isNotEmpty;
      i++
    ) {
      await tester.pump(const Duration(milliseconds: 100));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    await tester.pumpAndSettle();
  }

  Future<void> mount(
    WidgetTester tester,
    DirectoryAdapter adapter, {
    String language = 'en',
    double scale = 1,
    Widget? home,
  }) async {
    final client = createClinicClient(
      () async =>
          throw StateError('Public browsing must not read an auth token'),
      transport: Dio()..httpClientAdapter = adapter,
    );
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          publicDirectoryApiProvider.overrideWith(
            (ref) => client.getDirectoryApi(),
          ),
          appLanguageProvider.overrideWith(() => DirectoryLanguage(language)),
        ],
        child: MaterialApp(
          theme: bookwellTheme(),
          locale: Locale(language),
          supportedLocales: const [Locale('en'), Locale('ar')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: home ?? const NativeDirectoryScreen(),
        ),
      ),
    );
    await settle(tester);
  }

  Future<void> tap(WidgetTester tester, Finder target) async {
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await settle(tester);
  }

  testWidgets(
    'native directory opens public details without an account or bearer',
    (tester) async {
      final adapter = DirectoryAdapter();
      await mount(tester, adapter);
      expect(find.text('Synthetic clinic'), findsOneWidget);
      await tap(tester, find.widgetWithText(OutlinedButton, 'View clinic'));
      expect(find.text('Synthetic public details'), findsOneWidget);
      expect(adapter.requests.length, 2);
      expect(
        adapter.requests.every(
          (r) =>
              r.method == 'GET' &&
              r.headers['Authorization'] == null &&
              !r.followRedirects &&
              r.headers['Cache-Control'] == 'no-store',
        ),
        isTrue,
      );
    },
  );
  testWidgets(
    'native directory uses bounded server pagination and allows going back',
    (tester) async {
      final adapter = DirectoryAdapter();
      await mount(tester, adapter);
      await tap(tester, find.widgetWithText(FilledButton, 'More clinics'));
      expect(find.text('Second synthetic clinic'), findsOneWidget);
      expect(adapter.requests.last.queryParameters['after'], 1);
      await tap(
        tester,
        find.widgetWithText(OutlinedButton, 'Previous clinics'),
      );
      expect(find.text('Synthetic clinic'), findsOneWidget);
    },
  );
  testWidgets(
    'native filters remain collapsed until requested and reset pagination',
    (tester) async {
      final adapter = DirectoryAdapter();
      await mount(tester, adapter);
      expect(find.byType(TextField), findsNothing);
      await tap(tester, find.text('Filter clinics'));
      final field = find.byType(TextField).first;
      await tester.ensureVisible(field);
      await tester.tap(field);
      await tester.enterText(field, 'طب عام');
      await tap(tester, find.widgetWithText(FilledButton, 'Apply filters'));
      expect(adapter.requests.last.queryParameters['specialty'], 'طب عام');
      expect(adapter.requests.last.queryParameters['limit'], 12);
      expect(adapter.requests.last.queryParameters['after'], 0);
      await tap(tester, find.widgetWithText(TextButton, 'Clear filters'));
      expect(adapter.requests.last.queryParameters['specialty'], isNull);
    },
  );
  testWidgets(
    'native directory gives an honest empty state without invented clinics',
    (tester) async {
      await mount(tester, DirectoryAdapter()..empty = true);
      expect(
        find.text('No clinics have published a profile yet.'),
        findsOneWidget,
      );
      expect(find.text('View clinic'), findsNothing);
    },
  );
  testWidgets(
    'native directory failure is safe and retry loads the real response',
    (tester) async {
      final adapter = DirectoryAdapter()..fail = true;
      await mount(tester, adapter);
      expect(find.text('private-provider-detail'), findsNothing);
      adapter.fail = false;
      await tap(tester, find.widgetWithText(OutlinedButton, 'Try again'));
      expect(find.text('Synthetic clinic'), findsOneWidget);
    },
  );
  testWidgets(
    'native withdrawn clinic displays unavailable rather than stale details',
    (tester) async {
      final adapter = DirectoryAdapter()..withdrawn = true;
      await mount(
        tester,
        adapter,
        home: const NativePublicClinicScreen(slug: slug),
      );
      expect(
        find.text('This clinic profile is no longer available.'),
        findsOneWidget,
      );
      expect(find.text('Synthetic public details'), findsNothing);
    },
  );
  testWidgets(
    'native invalid profile identifiers never contact the directory API',
    (tester) async {
      final adapter = DirectoryAdapter();
      await mount(
        tester,
        adapter,
        home: const NativePublicClinicScreen(slug: 'private/unsafe'),
      );
      expect(adapter.requests, isEmpty);
      expect(
        find.text('This profile could not be loaded. Please try again.'),
        findsOneWidget,
      );
    },
  );
  testWidgets('native Arabic clinic directory fits320px enlarged text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await mount(tester, DirectoryAdapter(), language: 'ar', scale: 1.5);
    expect(find.text('عيادة تجريبية'), findsOneWidget);
    await tap(tester, find.widgetWithText(OutlinedButton, 'عرض العيادة'));
    expect(find.text('تفاصيل عامة تجريبية'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
