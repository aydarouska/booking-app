import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/l10n.dart';
import '../../core/services/notification_service.dart';
import '../../core/widgets/common.dart';
import '../../data/models/misc_models.dart';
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
    final l = context.l10n;
    final items = ref.watch(notificationsProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l.alerts)),
      body: AsyncView(
        value: items,
        onRetry: () => ref.invalidate(notificationsProvider),
        builder: (list) => list.isEmpty
            ? EmptyView(icon: Icons.notifications_none_rounded, message: l.noAlerts, hint: l.noAlertsHint)
            : ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                itemCount: list.length,
                separatorBuilder: (_, __) => const Divider(),
                itemBuilder: (_, i) => _tile(l, list[i]),
              ),
      ),
    );
  }

  Widget _tile(L10n l, AppNotification n) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final offer = n.isWaitlistOffer;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        CircleAvatar(
          radius: 22,
          backgroundColor: offer ? scheme.primary : scheme.primaryContainer,
          child: Icon(
            offer ? Icons.bolt_rounded : Icons.event_available_outlined,
            size: 22,
            color: offer ? scheme.onPrimary : scheme.onPrimaryContainer,
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(l.alertTitle(n), style: theme.textTheme.titleSmall),
            const SizedBox(height: 2),
            Text(l.alertBody(n)),
            const SizedBox(height: 4),
            Text(l.dayTime(n.createdAt), style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
            // ⭐ زرار تأكيد عرض قائمة الانتظار — العرض صالح 15 دقيقة بس
            if (offer && n.waitlistId != null) ...[
              const SizedBox(height: 10),
              FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size(110, 44)),
                onPressed: () => _accept(n.waitlistId!),
                child: Text(l.accept),
              ),
            ],
          ]),
        ),
      ]),
    );
  }

  Future<void> _accept(String waitlistId) async {
    final l = context.l10n;
    try {
      final booking = await ref.read(bookingRepoProvider).acceptWaitlistOffer(waitlistId);
      // من غير await لان الحجز تم خلاص، و طلب الاذن او خطا فى التذكير مايصحش يوقف الشاشه
      NotificationService.instance.scheduleBookingReminders(
        l10n: l,
        bookingId: booking['id'] as String,
        placeName: l.thePlace,
        startsAt: DateTime.parse(booking['starts_at'] as String).toLocal(),
      ).ignore();
      ref.invalidate(myBookingsProvider);
      if (!mounted) return;
      showSnack(context, l.offerAccepted);
      context.go('/my-bookings');
    } catch (e) {
      if (mounted) showSnack(context, l.error(e));
    }
  }
}
