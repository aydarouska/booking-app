// هو ملف لـ شاشه حسابى و هو خاص بـ اللغه و ادارة الاماكن و تسجيل الخروج
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/l10n.dart';
import '../../core/l10n/locale_controller.dart';
import '../../providers/providers.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final profile = ref.watch(myProfileProvider).valueOrNull;
    final email = ref.watch(supabaseProvider).auth.currentUser?.email ?? '';
    final name = profile == null ? '' : l.pick(profile.fullName, profile.fullNameEn);
    final isOwner = profile?.isOwner ?? false;

    return Scaffold(
      appBar: AppBar(title: Text(l.profile)),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 32), children: [
        Row(children: [
          CircleAvatar(
            radius: 32,
            backgroundColor: scheme.secondary,
            child: Text(
              // اول حرف من الاسم، و لو مفيش اسم اول حرف من الايميل
              (name.isNotEmpty ? name : email).characters.take(1).toString().toUpperCase(),
              style: theme.textTheme.titleLarge?.copyWith(color: scheme.onSecondary),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name.isNotEmpty ? name : email, style: theme.textTheme.titleMedium),
              if (name.isNotEmpty) Text(email, style: TextStyle(color: scheme.onSurfaceVariant)),
              Text(isOwner ? l.iAmOwner : l.iAmCustomer, style: TextStyle(color: scheme.onSurfaceVariant)),
            ]),
          ),
        ]),
        const SizedBox(height: 32),
        Text(l.language, style: theme.textTheme.titleSmall),
        const SizedBox(height: 10),
        SegmentedButton<String>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: 'en', label: Text('English')),
            ButtonSegment(value: 'ar', label: Text('العربية')),
          ],
          selected: {ref.watch(localeProvider).languageCode},
          onSelectionChanged: (s) => ref.read(localeProvider.notifier).set(s.first),
        ),
        const SizedBox(height: 28),
        const Divider(),
        _row(context, Icons.calendar_today_outlined, l.bookings, () => context.go('/my-bookings')),
        if (isOwner) ...[
          _row(context, Icons.insights_outlined, l.myPlaces, () => context.go('/owner')),
          _row(context, Icons.add_business_outlined, l.addPlace, () => context.push('/owner/new')),
        ],
        ListTile(
          contentPadding: EdgeInsets.zero,
          minTileHeight: 60,
          leading: Icon(Icons.logout_rounded, color: scheme.error),
          title: Text(l.signOut, style: theme.textTheme.titleSmall?.copyWith(color: scheme.error)),
          onTap: () => ref.read(authRepoProvider).signOut(),
        ),
      ]),
    );
  }

  Widget _row(BuildContext context, IconData icon, String label, VoidCallback onTap) => Column(children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          minTileHeight: 60,
          leading: Icon(icon),
          title: Text(label, style: Theme.of(context).textTheme.titleSmall),
          // chevron_right بينعكس لوحده فى العربى
          trailing: const Icon(Icons.chevron_right),
          onTap: onTap,
        ),
        const Divider(),
      ]);
}
