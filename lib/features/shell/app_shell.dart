// هو ملف لـ شريط التنقل اللى تحت و هو خاص بـ التبديل بين شاشات التطبيق الاساسيه
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/l10n.dart';
import '../../providers/providers.dart';

class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.shell});
  final StatefulNavigationShell shell;

  // ارقام ال branches زى ترتيبها فى app_router.dart
  static const _bookings = 1, _owner = 2, _alerts = 3;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final isOwner = ref.watch(myProfileProvider).valueOrNull?.isOwner ?? false;
    final unread = ref.watch(unreadCountProvider);

    // لوحه التحكم بتظهر لـ صاحب المكان بس، و مكانها بتظهر حجوزاتى لـ العميل
    final items = <(int, IconData, IconData, String)>[
      (0, Icons.search, Icons.search, l.explore),
      if (isOwner)
        (_owner, Icons.insights_outlined, Icons.insights, l.dashboard)
      else
        (_bookings, Icons.calendar_today_outlined, Icons.calendar_today, l.bookings),
      (_alerts, Icons.notifications_none_rounded, Icons.notifications_rounded, l.alerts),
      (4, Icons.person_outline_rounded, Icons.person_rounded, l.profile),
    ];
    final current = items.indexWhere((i) => i.$1 == shell.currentIndex);

    return Scaffold(
      body: shell,
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: Theme.of(context).colorScheme.outlineVariant)),
        ),
        child: NavigationBar(
          // صاحب المكان ممكن يفتح حجوزاتى من حسابى، و وقتها بنعلم على حسابى
          selectedIndex: current == -1 ? items.length - 1 : current,
          onDestinationSelected: (i) {
            final branch = items[i].$1;
            // الضغط على نفس التبويب مره تانيه بيرجع لاول الشاشه
            shell.goBranch(branch, initialLocation: branch == shell.currentIndex);
            if (branch == _alerts) ref.read(notificationRepoProvider).markAllRead().ignore();
          },
          destinations: [
            for (final (branch, icon, selectedIcon, label) in items)
              NavigationDestination(
                icon: Badge(isLabelVisible: branch == _alerts && unread > 0, label: Text('$unread'), child: Icon(icon)),
                selectedIcon: Icon(selectedIcon),
                label: label,
                tooltip: '', // الاسم مكتوب تحت الايقونه اصلا
              ),
          ],
        ),
      ),
    );
  }
}
