// هو ملف لـ صفحه المكان و هو خاص بـ عرض الصوره و البيانات و الخدمات و التقييمات
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/l10n.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/business_cover.dart';
import '../../core/widgets/common.dart';
import '../../data/models/business.dart';
import '../../data/models/misc_models.dart';
import '../../providers/providers.dart';
import '../home/home_screen.dart' show RatingLabel;

class BusinessDetailsScreen extends ConsumerWidget {
  const BusinessDetailsScreen({super.key, required this.businessId});
  final String businessId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final business = ref.watch(businessProvider(businessId));
    return Scaffold(
      // فى حاله التحميل او الخطا بنعرض AppBar عادى عشان المستخدم يعرف يرجع
      appBar: business.hasValue ? null : AppBar(),
      body: AsyncView(
        value: business,
        onRetry: () => ref.invalidate(businessProvider(businessId)),
        builder: (b) => CustomScrollView(slivers: [
          SliverAppBar(
            pinned: true,
            expandedHeight: 270,
            automaticallyImplyLeading: false,
            leadingWidth: 68,
            leading: Padding(
              padding: const EdgeInsetsDirectional.only(start: 16),
              child: Center(
                child: IconButton.filled(
                  tooltip: context.l10n.back,
                  style: IconButton.styleFrom(
                    backgroundColor: Theme.of(context).colorScheme.surface,
                    foregroundColor: Theme.of(context).colorScheme.onSurface,
                    minimumSize: const Size(44, 44),
                  ),
                  // لو الصفحه اتفتحت من لينك مباشر مفيش صفحه نرجع لها، فبنروح للرئيسيه
                  onPressed: () => context.canPop() ? context.pop() : context.go('/'),
                  icon: const Icon(Icons.arrow_back_rounded),
                ),
              ),
            ),
            flexibleSpace: FlexibleSpaceBar(background: BusinessCover(type: b.type, imageUrl: b.imageUrl, iconSize: 72)),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 40),
            sliver: SliverList.list(children: [
              _Info(business: b),
              const SizedBox(height: 28),
              Text(context.l10n.services, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 4),
              AsyncView(
                value: ref.watch(servicesProvider(businessId)),
                onRetry: () => ref.invalidate(servicesProvider(businessId)),
                builder: (list) => list.isEmpty
                    ? EmptyView(icon: Icons.event_note_outlined, message: context.l10n.noServices)
                    : Column(children: [
                        for (final (i, s) in list.indexed) ...[
                          if (i > 0) const Divider(),
                          _ServiceRow(businessId: b.id, currency: b.currency, service: s),
                        ],
                      ]),
              ),
              const SizedBox(height: 28),
              Text(context.l10n.reviews, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 8),
              AsyncView(
                value: ref.watch(reviewsProvider(businessId)),
                onRetry: () => ref.invalidate(reviewsProvider(businessId)),
                builder: (list) => list.isEmpty
                    ? Text(context.l10n.noReviews,
                        style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant))
                    : Column(children: [for (final r in list) _ReviewTile(review: r)]),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _Info extends StatelessWidget {
  const _Info({required this.business});
  final Business business;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final b = business;

    Widget line(IconData icon, Widget child) => Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Row(children: [
            Icon(icon, size: 20, color: muted),
            const SizedBox(width: 10),
            Expanded(child: child),
          ]),
        );

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(l.pick(b.name, b.nameEn), style: theme.textTheme.headlineMedium?.copyWith(fontSize: 26)),
      const SizedBox(height: 6),
      Row(children: [
        RatingLabel(business: b, showCount: true),
        Text('  ·  ${l.businessTypeOne(b.type)}', style: TextStyle(color: muted)),
      ]),
      const SizedBox(height: 6),
      line(Icons.place_outlined,
          Text(l.fullAddress(b))),
      if (b.phone != null && b.phone!.isNotEmpty)
        line(
          Icons.phone_outlined,
          // رقم التليفون بيتكتب من الشمال لليمين حتى فى العربى، و بيفضل واقف جنب الايقونه
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text(b.phone!, textDirection: TextDirection.ltr),
          ),
        ),
      const SizedBox(height: 18),
      SoftNote(icon: Icons.verified_user_outlined, text: l.depositNote(b.depositPolicy)),
    ]);
  }
}

class _ServiceRow extends StatelessWidget {
  const _ServiceRow({required this.businessId, required this.currency, required this.service});
  final String businessId;
  final String currency;
  final Service service;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final s = service;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(l.pick(s.name, s.nameEn), style: theme.textTheme.titleSmall?.copyWith(fontSize: 16)),
            const SizedBox(height: 3),
            Text(l.minutes(s.durationMinutes), style: TextStyle(color: theme.colorScheme.onSurfaceVariant)),
            const SizedBox(height: 3),
            Text(l.money(s.price, currency), style: const TextStyle(fontWeight: FontWeight.w700)),
          ]),
        ),
        FilledButton(
          // minimumSize صغير هنا لأن الثيم العام بيخلي الزراير بعرض الشاشة
          style: FilledButton.styleFrom(minimumSize: const Size(92, 46)),
          onPressed: () => context.push('/book/$businessId/${s.id}'),
          child: Text(l.book),
        ),
      ]),
    );
  }
}

class _ReviewTile extends StatelessWidget {
  const _ReviewTile({required this.review});
  final Review review;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final r = review;
    final name = l.pick(r.customerName, r.customerNameEn);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(name.isEmpty ? l.customer : name, style: Theme.of(context).textTheme.titleSmall)),
          for (var i = 1; i <= 5; i++)
            Icon(Icons.star_rounded, size: 18, color: i <= r.rating ? AppTheme.star : scheme.outlineVariant),
        ]),
        if (r.comment != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text(r.comment!)),
        Text(l.day(r.createdAt), style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant)),
      ]),
    );
  }
}
