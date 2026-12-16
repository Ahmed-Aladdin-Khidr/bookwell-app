import 'dart:async';
import 'dart:ui';
import 'package:bookwell_sdk/bookwell_sdk.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../features/auth/data/auth_providers.dart';
import '../i18n/app_language.dart';
import 'native_usage.dart';
import 'native_usage_provider.dart';
import 'usage_navigation_observer.dart';

class NativeUsageBoundary extends ConsumerStatefulWidget {
  const NativeUsageBoundary({
    required this.builder,
    this.patientLanding = false,
    super.key,
  });
  final bool patientLanding;
  final Widget Function(NavigatorObserver observer) builder;
  @override
  ConsumerState<NativeUsageBoundary> createState() =>
      _NativeUsageBoundaryState();
}

class _NativeUsageBoundaryState extends ConsumerState<NativeUsageBoundary>
    with WidgetsBindingObserver {
  late final UsageNavigationObserver _observer;
  FlutterExceptionHandler? _previousFlutter;
  bool Function(Object, StackTrace)? _previousPlatform;
  ErrorWidgetBuilder? _previousBuilder;
  late final FlutterExceptionHandler _flutterHandler;
  late final bool Function(Object, StackTrace) _platformHandler;
  late final ErrorWidgetBuilder _safeBuilder;
  bool _arabic = false;
  NativeUsage? get _usage =>
      mounted ? ref.read(nativeUsageProvider).asData?.value : null;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _observer = UsageNavigationObserver(
      readUsage: () => _usage,
      landingScreen: widget.patientLanding ? UsageEventScreenEnum.app : null,
      rootScreen: () {
        final identity = ref.read(authIdentityProvider);
        if (identity.isLoading && !identity.hasValue) {
          return null;
        }
        final user = identity.asData?.value;
        return user == null
            ? ref.read(nativeAuthUsageScreenProvider)
            : user.verified
            ? UsageEventScreenEnum.profile
            : UsageEventScreenEnum.verification;
      },
    );
    _previousFlutter = FlutterError.onError;
    _previousPlatform = PlatformDispatcher.instance.onError;
    _previousBuilder = ErrorWidget.builder;
    _flutterHandler = (details) {
      _usage?.track(
        UsageEventEventEnum.appError,
        UsageEventScreenEnum.app,
        outcome: UsageEventOutcomeEnum.unknown,
      );
      if (kDebugMode) {
        _previousFlutter?.call(details);
      }
    };
    _platformHandler = (error, stack) {
      _usage?.track(
        UsageEventEventEnum.appError,
        UsageEventScreenEnum.app,
        outcome: UsageEventOutcomeEnum.unknown,
      );
      return kDebugMode
          ? (_previousPlatform?.call(error, stack) ?? false)
          : true;
    };
    _safeBuilder = (_) => Directionality(
      textDirection: _arabic ? TextDirection.rtl : TextDirection.ltr,
      child: ColoredBox(
        color: const Color(0xfff6faf8),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              _arabic
                  ? 'تعذر عرض الشاشة. أعد فتح Bookwell.'
                  : 'This screen could not be displayed. Please reopen Bookwell.',
              style: const TextStyle(color: Color(0xff214348), fontSize: 18),
            ),
          ),
        ),
      ),
    );
    FlutterError.onError = _flutterHandler;
    PlatformDispatcher.instance.onError = _platformHandler;
    if (!kDebugMode) {
      ErrorWidget.builder = _safeBuilder;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.detached) {
      _usage?.abandonPending();
    }
    if (state != AppLifecycleState.resumed) {
      final service = _usage;
      if (service != null) {
        unawaited(service.flush());
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (FlutterError.onError == _flutterHandler) {
      FlutterError.onError = _previousFlutter;
    }
    if (PlatformDispatcher.instance.onError == _platformHandler) {
      PlatformDispatcher.instance.onError = _previousPlatform;
    }
    if (ErrorWidget.builder == _safeBuilder && _previousBuilder != null) {
      ErrorWidget.builder = _previousBuilder!;
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _arabic = ref.watch(appLanguageProvider) == 'ar';
    ref.watch(nativeUsageProvider);
    ref.listen(nativeUsageProvider, (_, next) {
      if (next.hasValue) {
        _observer.refresh();
      }
    });
    ref.listen(nativeAuthUsageScreenProvider, (_, _) => _observer.refresh());
    ref.listen(authIdentityProvider, (_, next) {
      if (next.hasError) {
        _usage?.track(
          UsageEventEventEnum.appError,
          UsageEventScreenEnum.signin,
          outcome: UsageEventOutcomeEnum.unavailable,
        );
      }
      _observer.refresh();
    });
    return widget.builder(_observer);
  }
}
