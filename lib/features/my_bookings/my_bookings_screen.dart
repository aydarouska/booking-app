import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/l10n.dart';
import '../../core/services/notification_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/business_cover.dart';
import '../../core/widgets/common.dart';
import '../../data/models/booking.dart';
import '../../providers/providers.dart';

class MyBookingsScreen extends ConsumerWidget {
  const MyBookingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final bookings = ref.watch(myBookingsProvider);

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(l.bookings),
          bottom: TabBar(tabs: [Tab(text: l.upcoming), Tab(text: l.past)]),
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
              _list(ref, upcoming, l.noUpcoming, hint: l.noUpcomingHint, action: _findPlace(context)),
              _list(ref, past, l.noPast),
            ]);
          },
        ),
      ),
    );
  }

  Widget _findPlace(BuildContext context) => FilledButton(
        style: FilledButton.styleFrom(minimumSize: const Size(180, 48)),
        onPressed: () => context.go('/'),
        child: Text(context.l10n.findPlace),
      );

  Widget _list(WidgetRef ref, List<Booking> items, String empty, {String? hint, Widget? action}) {
    if (items.isEmpty) {
      return EmptyView(icon: Icons.calendar_today_outlined, message: empty, hint: hint, action: action);
    }
    return RefreshIndicator(
      onRefresh: () => ref.refresh(myBookingsProvider.future),
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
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
    final l = context.l10n;
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final b = booking;
    final canReview = b.status == BookingStatus.completed && !b.hasReview;
    final how = l.pick(b.depositInstructions, b.depositInstructionsEn);

    return AppCard(
      margin: const EdgeInsets.only(bottom: 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: SizedBox(
              width: 72,
              height: 72,
              child: BusinessCover(type: b.businessType, imageUrl: b.businessImageUrl, iconSize: 26),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(l.pick(b.businessName, b.businessNameEn), style: theme.textTheme.titleMedium),
              Text(
                '${l.pick(b.serviceName, b.serviceNameEn)}  ·  ${l.pick(b.resourceName, b.resourceNameEn)}',
                style: TextStyle(color: muted),
              ),
              const SizedBox(height: 4),
              Text(l.dayTime(b.startsAt), style: const TextStyle(fontWeight: FontWeight.w600)),
            ]),
          ),
        ]),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          StatusPill(label: l.bookingStatus(b.status), color: b.status.color),
          if (b.source == 'waitlist') StatusPill(label: l.fromWaitlist, color: AppTheme.palette.deep),
        ]),

        // تعليمات العربون لو لسه مااتدفعش
        if (b.status == BookingStatus.pendingDeposit) ...[
          const SizedBox(height: 12),
          SoftNote(
            icon: Icons.payments_outlined,
            text: l.payDeposit(l.money(b.depositAmount, b.currency), how.isEmpty ? null : how),
          ),
        ],
        if (b.isUpcoming) ...[
          const SizedBox(height: 14),
          OutlinedButton(onPressed: () => _cancel(context, ref), child: Text(l.cancelBooking)),
        ],
        if (canReview) ...[
          const SizedBox(height: 14),
          OutlinedButton.icon(
            icon: const Icon(Icons.star_rounded, color: AppTheme.star),
            label: Text(l.rate),
            onPressed: () => _review(context, ref),
          ),
        ],
      ]),
    );
  }

  Future<void> _cancel(BuildContext context, WidgetRef ref) async {
    // تحذير لو الإلغاء متأخر لأنه هيأثر على درجة الالتزام (درع الغياب)
    final l = context.l10n;
    final warning = booking.isLateCancellation ? l.cancelLate : l.cancelEarly;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.cancelTitle),
        content: Text(warning),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l.keepIt)),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(80, 40)),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l.cancelBooking),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(bookingRepoProvider).cancel(booking.id);
      await NotificationService.instance.cancelBookingReminders(booking.id);
      ref.invalidate(myBookingsProvider);
      if (context.mounted) showSnack(context, l.cancelled);
    } catch (e) {
      if (context.mounted) showSnack(context, l.error(e));
    }
  }

  Future<void> _review(BuildContext context, WidgetRef ref) async {
    final l = context.l10n;
    int rating = 5;
    final comment = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      // StatefulBuilder: عشان النجوم تتحدث جوه الـ Dialog من غير ما نعمل ويدجت منفصلة
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(l.rateTitle(l.pick(booking.businessName, booking.businessNameEn))),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (var i = 1; i <= 5; i++)
                IconButton(
                  // 5 نجوم لازم يدخلوا فى عرض الـ Dialog على الموبايلات الصغيره
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                  icon: Icon(i <= rating ? Icons.star_rounded : Icons.star_outline_rounded, color: AppTheme.star, size: 32),
                  onPressed: () => setState(() => rating = i),
                ),
            ]),
            TextField(controller: comment, maxLines: 3, decoration: InputDecoration(hintText: l.commentHint)),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l.later)),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(80, 40)),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(l.send),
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
      if (context.mounted) showSnack(context, l.thanksForReview);
    } catch (e) {
      if (context.mounted) showSnack(context, l.error(e));
    }
  }
}
