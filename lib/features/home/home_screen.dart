import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/widgets/common.dart';
import '../../data/models/business.dart';
import '../../providers/providers.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  BusinessType? _type; // null = الكل
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final businesses = ref.watch(businessesProvider(_type));
    final profile = ref.watch(myProfileProvider).valueOrNull;
    final unread = ref.watch(unreadCountProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('حجزي'),
        actions: [
          IconButton(
            tooltip: 'الإشعارات',
            // Badge = النقطة الحمرا بعدد الإشعارات الجديدة
            icon: Badge(isLabelVisible: unread > 0, label: Text('$unread'), child: const Icon(Icons.notifications_outlined)),
            onPressed: () => context.push('/notifications'),
          ),
          PopupMenuButton<String>(
            onSelected: (v) async {
              switch (v) {
                case 'bookings':
                  context.push('/my-bookings');
                case 'owner':
                  context.push('/owner');
                case 'logout':
                  await ref.read(authRepoProvider).signOut();
              }
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'bookings', child: Text('حجوزاتي')),
              if (profile?.isOwner ?? false) const PopupMenuItem(value: 'owner', child: Text('لوحة التحكم')),
              const PopupMenuItem(value: 'logout', child: Text('تسجيل خروج')),
            ],
          ),
        ],
      ),
      body: RefreshIndicator(
        // السحب لتحت = نجيب البيانات من جديد
        onRefresh: () => ref.refresh(businessesProvider(_type).future),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (profile != null)
              Text('أهلاً ${profile.fullName.split(' ').first} 👋', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 12),
            TextField(
              decoration: const InputDecoration(hintText: 'دوّر باسم المكان أو المنطقة', prefixIcon: Icon(Icons.search)),
              onChanged: (v) => setState(() => _search = v.trim()),
            ),
            const SizedBox(height: 12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                _chip(null, 'الكل', Icons.apps),
                for (final t in BusinessType.values) _chip(t, t.label, t.icon),
              ]),
            ),
            const SizedBox(height: 8),
            AsyncView(
              value: businesses,
              onRetry: () => ref.invalidate(businessesProvider(_type)),
              builder: (list) {
                // البحث بيحصل على الموبايل (مش طلب جديد للسيرفر) لأن العدد صغير
                final filtered = list
                    .where((b) => _search.isEmpty || b.name.contains(_search) || b.city.contains(_search) || b.address.contains(_search))
                    .toList();
                if (filtered.isEmpty) {
                  return const EmptyView(icon: Icons.search_off, message: 'مفيش أماكن مطابقة');
                }
                return Column(children: [for (final b in filtered) _BusinessCard(business: b)]);
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _chip(BusinessType? type, String label, IconData icon) => Padding(
        padding: const EdgeInsetsDirectional.only(end: 8),
        child: ChoiceChip(
          avatar: Icon(icon, size: 18),
          label: Text(label),
          selected: _type == type,
          onSelected: (_) => setState(() => _type = type),
        ),
      );
}

class _BusinessCard extends StatelessWidget {
  const _BusinessCard({required this.business});
  final Business business;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AppCard(
      onTap: () => context.push('/business/${business.id}'),
      child: Row(children: [
        CircleAvatar(
          radius: 28,
          backgroundColor: scheme.primaryContainer,
          backgroundImage: business.imageUrl != null ? NetworkImage(business.imageUrl!) : null,
          child: business.imageUrl == null ? Icon(business.type.icon, color: scheme.onPrimaryContainer) : null,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(business.name, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 2),
            Text('${business.city} • ${business.address}',
                maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: scheme.outline)),
          ]),
        ),
        Column(children: [
          const Icon(Icons.star_rounded, color: Colors.amber),
          Text(business.ratingCount == 0 ? 'جديد' : business.ratingAvg.toStringAsFixed(1)),
        ]),
      ]),
    );
  }
}
