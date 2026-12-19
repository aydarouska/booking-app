import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/services/notification_service.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/common.dart';
import '../../data/models/booking.dart';
import '../../providers/providers.dart';

class MyBookingsScreen extends ConsumerWidget {
  const MyBookingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bookings = ref.watch(myBookingsProvider);

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('حجوزاتي'),
          bottom: const TabBar(tabs: [Tab(text: 'الجاية'), Tab(text: 'السابقة')]),
        ),
        body: AsyncView(
          value: bookings,
          onRetry: () => ref.invalidate(myBookingsProvider),
          builder: (list) {
            // الجاية: مرتبة من الأقرب للأبعد (عكس ترتيب السيرفر)
            final upcoming = list.where((b) => b.isUpcoming).toList()
              ..sort((a, b) => a.startsAt.compareTo(b.startsAt));
            final past = list.where((b) => !b.isUpcoming).toList();
            return TabBarView(children: [
              _list(context, ref, upcoming, 'مفيش حجوزات جاية — يلا احجز'),
              _list(context, ref, past, 'لسه مفيش حجوزات سابقة'),
            ]);
          },
        ),
      ),
    );
  }

  Widget _list(BuildContext context, WidgetRef ref, List<Booking> items, String empty) {
    if (items.isEmpty) return EmptyView(icon: Icons.event_busy, message: empty);
    return RefreshIndicator(
      onRefresh: () => ref.refresh(myBookingsProvider.future),
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: items.length,
        itemBuilder: (_, i) => _BookingCard(booking: items[i]),
      ),
    );
  }
}

class _BookingCard extends ConsumerWidget {
  const _BookingCard({required this.booking});
  final Booking booking;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final b = booking;
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(b.businessName ?? '', style: Theme.of(context).textTheme.titleMedium)),
          Chip(
            label: Text(b.status.label, style: const TextStyle(color: Colors.white)),
            backgroundColor: b.status.color,
            visualDensity: VisualDensity.compact,
          ),
        ]),
        Text('${b.serviceName ?? ''} • ${b.resourceName ?? ''}'),
        Text(Fmt.dayTime(b.startsAt)),
        if (b.source == 'waitlist') const Text('🎉 الميعاد ده جالك من قائمة الانتظار'),

        // تعليمات العربون لو لسه مااتدفعش
        if (b.status == BookingStatus.pendingDeposit) ...[
          const SizedBox(height: 8),
          Text(
            'ادفع العربون ${Fmt.money(b.depositAmount)} خلال 30 دقيقة من الحجز'
            '${b.depositInstructions != null ? ' على: ${b.depositInstructions}' : ''}، '
            'وصاحب المكان هيأكد.',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ],

        const SizedBox(height: 8),
        Row(mainAxisAlignment: MainAxisAlignment.end, children: [
          if (b.isUpcoming)
            TextButton.icon(
              icon: const Icon(Icons.close),
              label: const Text('إلغاء'),
              onPressed: () => _cancel(context, ref),
            ),
          if (b.status == BookingStatus.completed && !b.hasReview)
            TextButton.icon(
              icon: const Icon(Icons.star_outline),
              label: const Text('قيّم'),
              onPressed: () => _review(context, ref),
            ),
        ]),
      ]),
    );
  }

  Future<void> _cancel(BuildContext context, WidgetRef ref) async {
    // تحذير لو الإلغاء متأخر لأنه هيأثر على درجة الالتزام (درع الغياب)
    final warning = booking.isLateCancellation
        ? '⚠️ فاضل أقل من 3 ساعات على الميعاد، والإلغاء المتأخر بيقلل درجة التزامك وممكن يزود العربون عليك بعدين.'
        : 'الميعاد هيتعرض أوتوماتيك على أول حد في قائمة الانتظار.';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('متأكد إنك عايز تلغي؟'),
        content: Text(warning),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('لأ')),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(80, 40)),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('الغي'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(bookingRepoProvider).cancel(booking.id);
      await NotificationService.instance.cancelBookingReminders(booking.id);
      ref.invalidate(myBookingsProvider);
      if (context.mounted) showSnack(context, 'اتلغى الحجز');
    } catch (e) {
      if (context.mounted) showSnack(context, friendlyError(e));
    }
  }

  Future<void> _review(BuildContext context, WidgetRef ref) async {
    int rating = 5;
    final comment = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      // StatefulBuilder: عشان النجوم تتحدث جوه الـ Dialog من غير ما نعمل ويدجت منفصلة
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text('قيّم ${booking.businessName ?? ''}'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (var i = 1; i <= 5; i++)
                IconButton(
                  icon: Icon(i <= rating ? Icons.star_rounded : Icons.star_outline_rounded, color: Colors.amber, size: 32),
                  onPressed: () => setState(() => rating = i),
                ),
            ]),
            TextField(controller: comment, maxLines: 3, decoration: const InputDecoration(hintText: 'اكتب رأيك (اختياري)')),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('بعدين')),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(80, 40)),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('ابعت'),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(businessRepoProvider).addReview(
            bookingId: booking.id,
            businessId: booking.businessId,
            rating: rating,
            comment: comment.text,
          );
      ref.invalidate(myBookingsProvider);
      ref.invalidate(reviewsProvider(booking.businessId));
      if (context.mounted) showSnack(context, 'شكراً على تقييمك 🌟');
    } catch (e) {
      if (context.mounted) showSnack(context, friendlyError(e));
    }
  }
}
