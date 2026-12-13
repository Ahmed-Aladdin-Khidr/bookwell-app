import 'package:bookwell_sdk/bookwell_sdk.dart';
import 'package:flutter/widgets.dart';
import 'native_usage.dart';

/// Route labels are fixed UI categories. Route arguments, slugs and account IDs are never read.
class UsageNavigationObserver extends NavigatorObserver {
  UsageNavigationObserver({required this.readUsage, required this.rootScreen});
  final NativeUsage? Function() readUsage;
  final UsageEventScreenEnum? Function() rootScreen;
  final _routes = <Route<dynamic>>[];
  void refresh() {
    final names = _routes
        .map((route) => route.settings.name)
        .whereType<String>();
    final name = names.isEmpty ? '/' : names.last;
    final screen = switch (name) {
      '/' => rootScreen(),
      'directory' || 'clinic_profile' => UsageEventScreenEnum.clinicDirectory,
      'reception' =>
        rootScreen() == UsageEventScreenEnum.profile
            ? UsageEventScreenEnum.clinic
            : rootScreen(),
      'public_queue' => UsageEventScreenEnum.queue,
      'patient_queue' || 'staff_queue' =>
        rootScreen() == UsageEventScreenEnum.profile
            ? UsageEventScreenEnum.queue
            : rootScreen(),
      'video' =>
        rootScreen() == UsageEventScreenEnum.profile
            ? UsageEventScreenEnum.video
            : rootScreen(),
      'notifications' || 'notification_context' =>
        rootScreen() == UsageEventScreenEnum.profile
            ? UsageEventScreenEnum.notifications
            : rootScreen(),
      'publication' => UsageEventScreenEnum.clinicPublication,
      'team' => UsageEventScreenEnum.staffTeam,
      'calendly' =>
        rootScreen() == UsageEventScreenEnum.profile
            ? UsageEventScreenEnum.clinicianIntegrations
            : rootScreen(),
      'availability' ||
      'public_availability' ||
      'slot_editor' => UsageEventScreenEnum.clinicAvailability,
      'booking' =>
        rootScreen() == UsageEventScreenEnum.profile
            ? UsageEventScreenEnum.booking
            : rootScreen(),
      'appointments' =>
        rootScreen() == UsageEventScreenEnum.profile
            ? UsageEventScreenEnum.appointment
            : rootScreen(),
      'usage_privacy' => UsageEventScreenEnum.app,
      _ => null,
    };
    if (screen == null) {
      return;
    }
    readUsage()?.view(
      screen,
      action: switch (name) {
        'directory' => UsageEventActionEnum.browseClinics,
        'clinic_profile' => UsageEventActionEnum.viewClinic,
        'public_availability' => UsageEventActionEnum.browseSlots,
        'slot_editor' => UsageEventActionEnum.createSlot,
        _ => null,
      },
    );
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _routes.add(route);
    refresh();
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _routes.remove(route);
    refresh();
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _routes.remove(route);
    refresh();
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    final index = oldRoute == null ? -1 : _routes.indexOf(oldRoute);
    if (index >= 0) {
      if (newRoute == null) {
        _routes.removeAt(index);
      } else {
        _routes[index] = newRoute;
      }
    } else if (newRoute != null) {
      _routes.add(newRoute);
    }
    refresh();
  }
}
