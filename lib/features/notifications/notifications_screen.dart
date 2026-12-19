import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/services/notification_service.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/common.dart';
import '../../providers/providers.dart';

class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  @override
  void initState() {
    super.initState();
    // أول ما الشاشة تفتح نعلّم الكل "اتقرى" — microtask عشان مانناديش ref جوه initState مباشرة
    Future.microtask(() => ref.read(notificationRepoProvider).markAllRead());
  }

  @override
  Widget build(BuildContext context) {
    final items = ref.watch(notificationsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('الإشعارات')),
      body: AsyncView(
        value: items,
        builder: (list) {
          if (list.isEmpty) return const EmptyView(icon: Icons.notifications_none, message: 'مفيش إشعارات');
          return ListView.separated(
            padding: const EdgeInsets.all(12),
            itemCount: list.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (_, i) {
              final n = list[i];
              return ListTile(
                leading: Icon(n.isWaitlistOffer ? Icons.bolt : Icons.notifications_outlined,
                    color: n.isWaitlistOffer ? Colors.orange : null),
                title: Text(n.title),
                subtitle: Text('${n.body}\n${Fmt.dayTime(n.createdAt)}'),
                isThreeLine: true,
                // ⭐ زرار تأكيد عرض قائمة الانتظار — العرض صالح 15 دقيقة بس
                trailing: n.isWaitlistOffer && n.waitlistId != null
                    ? FilledButton(
                        style: FilledButton.styleFrom(minimumSize: const Size(70, 36)),
                        onPressed: () => _accept(n.waitlistId!),
                        child: const Text('أكّد'),
                      )
                    : null,
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _accept(String waitlistId) async {
    try {
      final booking = await ref.read(bookingRepoProvider).acceptWaitlistOffer(waitlistId);
      await NotificationService.instance.scheduleBookingReminders(
        bookingId: booking['id'] as String,
        placeName: 'المكان',
        startsAt: DateTime.parse(booking['starts_at'] as String).toLocal(),
      );
      ref.invalidate(myBookingsProvider);
      if (!mounted) return;
      showSnack(context, 'الميعاد بقى بتاعك 🎉');
      context.push('/my-bookings');
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e));
    }
  }
}
