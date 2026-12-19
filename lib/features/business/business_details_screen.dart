import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/utils/formatters.dart';
import '../../core/widgets/common.dart';
import '../../providers/providers.dart';

class BusinessDetailsScreen extends ConsumerWidget {
  const BusinessDetailsScreen({super.key, required this.businessId});
  final String businessId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final business = ref.watch(businessProvider(businessId));
    final services = ref.watch(servicesProvider(businessId));
    final reviews = ref.watch(reviewsProvider(businessId));
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: Text(business.valueOrNull?.name ?? '')),
      body: AsyncView(
        value: business,
        builder: (b) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // ---------- بيانات المكان ----------
            AppCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Icon(b.type.icon, color: scheme.primary),
                  const SizedBox(width: 8),
                  Expanded(child: Text(b.name, style: Theme.of(context).textTheme.titleLarge)),
                  const Icon(Icons.star_rounded, color: Colors.amber),
                  Text(b.ratingCount == 0 ? 'جديد' : '${b.ratingAvg.toStringAsFixed(1)} (${b.ratingCount})'),
                ]),
                const SizedBox(height: 8),
                Row(children: [
                  const Icon(Icons.location_on_outlined, size: 18),
                  const SizedBox(width: 4),
                  Expanded(child: Text('${b.city} — ${b.address}')),
                ]),
                if (b.phone != null) ...[
                  const SizedBox(height: 4),
                  Row(children: [const Icon(Icons.phone_outlined, size: 18), const SizedBox(width: 4), Text(b.phone!)]),
                ],
              ]),
            ),
            const SizedBox(height: 16),

            // ---------- الخدمات ----------
            Text('الخدمات', style: Theme.of(context).textTheme.titleMedium),
            AsyncView(
              value: services,
              builder: (list) => list.isEmpty
                  ? const EmptyView(icon: Icons.design_services_outlined, message: 'لسه مفيش خدمات')
                  : Column(children: [
                      for (final s in list)
                        AppCard(
                          child: Row(children: [
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text(s.name, style: Theme.of(context).textTheme.titleSmall),
                                Text('${s.durationMinutes} دقيقة • ${Fmt.money(s.price)}',
                                    style: TextStyle(color: scheme.outline)),
                              ]),
                            ),
                            FilledButton.tonal(
                              // minimumSize صغير هنا لأن الثيم العام بيخلي الزراير بعرض الشاشة
                              style: FilledButton.styleFrom(minimumSize: const Size(80, 40)),
                              onPressed: () => context.push('/book/${b.id}/${s.id}'),
                              child: const Text('احجز'),
                            ),
                          ]),
                        ),
                    ]),
            ),
            const SizedBox(height: 16),

            // ---------- التقييمات ----------
            Text('آراء العملاء', style: Theme.of(context).textTheme.titleMedium),
            AsyncView(
              value: reviews,
              builder: (list) => list.isEmpty
                  ? const Padding(padding: EdgeInsets.all(16), child: Text('لسه مفيش تقييمات — كن أول واحد يقيّم بعد زيارتك'))
                  : Column(children: [
                      for (final r in list)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: CircleAvatar(child: Text(r.rating.toString())),
                          // '★' * r.rating = بنكرر النجمة بعدد التقييم
                          title: Text('${r.customerName ?? 'عميل'}  ${'★' * r.rating}'),
                          subtitle: r.comment == null ? null : Text(r.comment!),
                        ),
                    ]),
            ),
          ],
        ),
      ),
    );
  }
}
