import 'features/directory/presentation/native_clinic_campaign_entry.dart';
import 'features/push/data/push_providers.dart';
import 'features/auth/data/auth_providers.dart';
import 'features/home/presentation/native_patient_home.dart';
import 'core/analytics/native_usage_boundary.dart';
import 'core/branding/bookwell_brand.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'core/i18n/app_language.dart';
import 'features/notifications/presentation/native_notifications_screen.dart';
import 'email_identity.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';
import 'package:webview_flutter_wkwebview/webview_flutter_wkwebview.dart';
import 'app_policy.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ProviderScope(child: BookwellApp()));
}

final _nativeNavigatorKeyProvider = Provider<GlobalKey<NavigatorState>>(
  (ref) => GlobalKey<NavigatorState>(),
);

class BookwellApp extends ConsumerWidget {
  const BookwellApp({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final navigatorKey = ref.watch(_nativeNavigatorKeyProvider);
    final identity = ref.watch(authIdentityProvider).asData?.value;
    if (identity?.verified == true) {
      final uid = identity!.uid;
      ref.listen(nativePushLifecycleProvider(uid), (_, next) {
        final current = ref.read(authIdentityProvider).asData?.value;
        if (next.asData != null &&
            current?.uid == uid &&
            current?.verified == true) {
          navigatorKey.currentState?.pushNamed('notifications', arguments: uid);
        }
      });
    }
    return NativeUsageBoundary(
      patientLanding: true,
      builder: (observer) => MaterialApp(
        navigatorKey: navigatorKey,
        locale: Locale(ref.watch(appLanguageProvider)),
        supportedLocales: const [Locale('en'), Locale('ar')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        title: 'Bookwell',
        debugShowCheckedModeBanner: false,
        theme: bookwellTheme(),
        onGenerateInitialRoutes: (initialRoute) => initialClinicCampaignRoutes(
          initialRoute,
          (_) => const NativePatientHome(),
        ),
        onGenerateRoute: (settings) {
          final campaignRoute = clinicCampaignRoute(settings.name);
          if (campaignRoute != null) return campaignRoute;
          if (settings.name != 'notifications' ||
              settings.arguments is! String) {
            return null;
          }
          return MaterialPageRoute<void>(
            settings: settings,
            builder: (_) =>
                NativeNotificationsScreen(uid: settings.arguments! as String),
          );
        },
        navigatorObservers: [observer],
      ),
    );
  }
}

class ClinicShell extends StatefulWidget {
  const ClinicShell({super.key});
  @override
  State<ClinicShell> createState() => _ClinicShellState();
}

class _ClinicShellState extends State<ClinicShell> {
  late final WebViewController _web;
  String _language = Platform.localeName.toLowerCase().startsWith('ar')
      ? 'ar'
      : 'en';
  int _progress = 0;
  bool _offline = false, _canGoBack = false, _authBusy = false;
  Future<void>? _firebaseSetup;
  Timer? _loadTimer;
  AppCopy get copy => AppCopy(_language);
  @override
  void initState() {
    super.initState();
    PlatformWebViewControllerCreationParams params =
        const PlatformWebViewControllerCreationParams();
    if (WebViewPlatform.instance is WebKitWebViewPlatform) {
      params = WebKitWebViewControllerCreationParams(
        allowsInlineMediaPlayback: true,
        mediaTypesRequiringUserAction: const <PlaybackMediaTypes>{
          PlaybackMediaTypes.audio,
          PlaybackMediaTypes.video,
        },
      );
    }
    _web =
        WebViewController.fromPlatformCreationParams(
            params,
            onPermissionRequest: _mediaPermission,
          )
          ..setJavaScriptMode(JavaScriptMode.unrestricted)
          ..setBackgroundColor(const Color(0xfff6faf8))
          ..addJavaScriptChannel('BookwellNative', onMessageReceived: _message)
          ..setNavigationDelegate(
            NavigationDelegate(
              onNavigationRequest: _navigate,
              onPageStarted: (_) {
                if (!mounted) return;
                setState(() {
                  _offline = false;
                  _progress = 0;
                });
                _loadTimer?.cancel();
                _loadTimer = Timer(const Duration(seconds: 30), () {
                  if (mounted && _progress < 100) {
                    setState(() => _offline = true);
                  }
                });
              },
              onProgress: (value) {
                if (mounted) setState(() => _progress = value);
              },
              onPageFinished: (_) async {
                _loadTimer?.cancel();
                final back = await _web.canGoBack();
                if (mounted) {
                  setState(() {
                    _progress = 100;
                    _canGoBack = back;
                  });
                }
              },
              onWebResourceError: (error) {
                if (error.isForMainFrame == true && mounted) {
                  _loadTimer?.cancel();
                  setState(() => _offline = true);
                }
              },
            ),
          );
    if (_web.platform is AndroidWebViewController) {
      (_web.platform as AndroidWebViewController)
          .setMediaPlaybackRequiresUserGesture(true);
    }
    _restoreLanguage();
  }

  Future<void> _restoreLanguage() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString('bookwell_language');
    if (saved == 'ar' || saved == 'en') _language = saved!;
    if (!mounted) return;
    setState(() {});
    await _web.loadRequest(AppPolicy.start(_language));
  }

  Future<void> _switchLanguage() async {
    final next = _language == 'ar' ? 'en' : 'ar';
    await (await SharedPreferences.getInstance()).setString(
      'bookwell_language',
      next,
    );
    if (!mounted) return;
    setState(() => _language = next);
    await _web.loadRequest(AppPolicy.start(next));
  }

  Future<NavigationDecision> _navigate(NavigationRequest request) async {
    final uri = Uri.tryParse(request.url);
    if (uri == null) return NavigationDecision.prevent;
    if (AppPolicy.isOwn(uri)) return NavigationDecision.navigate;
    if (request.isMainFrame && AppPolicy.canOpenExternally(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
    return NavigationDecision.prevent;
  }

  Future<bool> _inPrivateApp() async {
    final uri = Uri.tryParse(await _web.currentUrl() ?? '');
    return uri != null && AppPolicy.isPrivate(uri);
  }

  Future<void> _mediaPermission(WebViewPermissionRequest request) async {
    if (!await _inPrivateApp() ||
        request.types.isEmpty ||
        request.types.any(
          (type) =>
              type != WebViewPermissionResourceType.camera &&
              type != WebViewPermissionResourceType.microphone,
        )) {
      await request.deny();
      return;
    }
    final needed = <Permission>[
      if (request.types.contains(WebViewPermissionResourceType.camera))
        Permission.camera,
      if (request.types.contains(WebViewPermissionResourceType.microphone))
        Permission.microphone,
    ];
    final status = await needed.request();
    if (status.values.every((value) => value.isGranted) &&
        await _inPrivateApp()) {
      await request.grant();
    } else {
      await request.deny();
    }
  }

  Future<void> _configure(Map<String, dynamic> config) async {
    if (config['projectId'] != AppPolicy.projectId) {
      throw StateError('Unexpected identity project');
    }
    final appId = Platform.isIOS ? config['iosAppId'] : config['androidAppId'];
    if (appId is! String ||
        config['apiKey'] is! String ||
        config['messagingSenderId'] is! String ||
        config['googleWebClientId'] is! String) {
      throw StateError('Identity configuration unavailable');
    }
    final options = FirebaseOptions(
      apiKey:
          (Platform.isIOS ? config['iosApiKey'] : config['androidApiKey'])
              as String? ??
          config['apiKey'] as String,
      appId: appId,
      messagingSenderId: config['messagingSenderId'] as String,
      projectId: AppPolicy.projectId,
      iosClientId: Platform.isIOS ? config['iosClientId'] as String? : null,
      iosBundleId: Platform.isIOS ? 'com.aladdinpop.bookwell' : null,
    );
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(options: options);
    } else if (Firebase.app().options.projectId != options.projectId ||
        Firebase.app().options.appId != options.appId) {
      throw StateError('Unexpected identity configuration');
    }
    await GoogleSignIn.instance.initialize(
      clientId: Platform.isIOS ? config['iosClientId'] as String? : null,
      serverClientId: config['googleWebClientId'] as String,
    );
  }

  Future<void> _respond(String id, Map<String, dynamic> result) async {
    if (!await _inPrivateApp()) return;
    final encoded = jsonEncode({'id': id, ...result});
    await _web.runJavaScript('window.BookwellNativeResult?.($encoded)');
  }

  Future<void> _message(JavaScriptMessage message) async {
    if (message.message.length > 12000 || !await _inPrivateApp()) return;
    Map<String, dynamic> data;
    try {
      data = jsonDecode(message.message) as Map<String, dynamic>;
    } catch (_) {
      return;
    }
    final id = data['id'];
    if (id is! String || !RegExp(r'^[a-zA-Z0-9_-]{1,80}$').hasMatch(id)) return;
    final kind = data['kind'];
    try {
      if (kind == 'configure') {
        final config = Map<String, dynamic>.from(data['config'] as Map);
        _firebaseSetup ??= _configure(config);
        try {
          await _firebaseSetup;
        } catch (_) {
          _firebaseSetup = null;
          rethrow;
        }
        await _respond(id, {'ok': true});
      } else if (kind == 'sign_in') {
        if (_firebaseSetup == null || _authBusy) {
          await _respond(id, {'error': 'try_again'});
          return;
        }
        _authBusy = true;
        try {
          await _firebaseSetup;
          await FirebaseAuth.instance.setLanguageCode(_language);
          final account = await GoogleSignIn.instance.authenticate();
          final credential = GoogleAuthProvider.credential(
            idToken: account.authentication.idToken,
          );
          final signed = await FirebaseAuth.instance.signInWithCredential(
            credential,
          );
          await _respond(id, {'token': await signed.user?.getIdToken()});
        } finally {
          _authBusy = false;
        }
      } else if (EmailIdentity.operations.contains(kind)) {
        if (_firebaseSetup == null) {
          await _respond(id, {'error': 'try_again'});
          return;
        }
        await _firebaseSetup;
        await _respond(
          id,
          await EmailIdentity.handle(kind as String, data, _language),
        );
      } else if (kind == 'token') {
        if (_firebaseSetup == null) {
          await _respond(id, {'token': null});
          return;
        }
        await _firebaseSetup;
        await _respond(id, {
          'token': await FirebaseAuth.instance.currentUser?.getIdToken(),
        });
      } else if (kind == 'sign_out') {
        if (_firebaseSetup != null) {
          await _firebaseSetup;
          await FirebaseAuth.instance.signOut();
          await GoogleSignIn.instance.signOut();
        }
        await _respond(id, {'ok': true});
      }
    } on FirebaseAuthException catch (error) {
      await _respond(id, {'error': error.code});
    } on GoogleSignInException catch (error) {
      await _respond(id, {
        'error': error.code == GoogleSignInExceptionCode.canceled
            ? 'sign_in_cancelled'
            : 'sign_in_unavailable',
      });
    } catch (_) {
      await _respond(id, {'error': 'sign_in_unavailable'});
    }
  }

  Future<void> _back() async {
    if (await _web.canGoBack()) {
      await _web.goBack();
    } else if (Platform.isAndroid) {
      await SystemNavigator.pop();
    }
  }

  @override
  void dispose() {
    _loadTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: copy.arabic ? TextDirection.rtl : TextDirection.ltr,
    child: PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _back();
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text(
            'Bookwell',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          leading: _canGoBack
              ? IconButton(
                  tooltip: copy.back,
                  onPressed: _back,
                  icon: const Icon(Icons.arrow_back),
                )
              : null,
          actions: [
            TextButton(
              onPressed: _switchLanguage,
              child: Text(copy.arabic ? 'English' : 'العربية'),
            ),
            IconButton(
              tooltip: copy.browser,
              onPressed: () => launchUrl(
                AppPolicy.start(_language),
                mode: LaunchMode.externalApplication,
              ),
              icon: const Icon(Icons.open_in_browser),
            ),
          ],
          bottom: _progress < 100 && !_offline
              ? PreferredSize(
                  preferredSize: const Size.fromHeight(3),
                  child: LinearProgressIndicator(
                    value: _progress / 100,
                    minHeight: 3,
                  ),
                )
              : null,
        ),
        body: SafeArea(
          child: _offline
              ? ConnectionPanel(
                  copy: copy,
                  onRetry: () => _web.reload(),
                  onBrowser: () => launchUrl(
                    AppPolicy.start(_language),
                    mode: LaunchMode.externalApplication,
                  ),
                )
              : WebViewWidget(controller: _web),
        ),
      ),
    ),
  );
}

class ConnectionPanel extends StatelessWidget {
  const ConnectionPanel({
    required this.copy,
    required this.onRetry,
    required this.onBrowser,
    super.key,
  });
  final AppCopy copy;
  final VoidCallback onRetry, onBrowser;
  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.wifi_off_rounded, size: 44),
            const SizedBox(height: 20),
            Text(
              copy.unavailable,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 12),
            Text(copy.reconnect, textAlign: TextAlign.center),
            const SizedBox(height: 24),
            FilledButton(onPressed: onRetry, child: Text(copy.retry)),
            const SizedBox(height: 8),
            TextButton(onPressed: onBrowser, child: Text(copy.browser)),
          ],
        ),
      ),
    ),
  );
}
