import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/i18n/app_language.dart';
import '../../auth/data/auth_providers.dart';
import '../../profile/data/account_provider.dart';
import '../data/notification_providers.dart';

class NativeNotificationAction extends ConsumerWidget {
  const NativeNotificationAction({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final identity = ref.watch(authIdentityProvider).asData?.value,
        ar = ref.watch(appLanguageProvider) == 'ar';
    if (identity?.verified != true) return const SizedBox.shrink();
    final uid = identity!.uid, account = ref.watch(accountProvider(uid));
    Widget button(int count) => IconButton(
      tooltip: ar ? 'الإشعارات' : 'Notifications',
      onPressed: () =>
          Navigator.of(context).pushNamed('notifications', arguments: uid),
      icon: Badge.count(
        count: count,
        isLabelVisible: count > 0,
        child: const Icon(Icons.notifications_outlined),
      ),
    );
    if (account.asData == null) return button(0);
    final poller = ref.watch(notificationSummaryProvider(uid));
    return ValueListenableBuilder(
      valueListenable: poller,
      builder: (context, state, _) => button(state.data?.unreadCount ?? 0),
    );
  }
}
