// هو ملف لـ شاشه الاستكشاف و هو خاص بـ البحث عن الاماكن و التصفيه بالنوع
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/l10n.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/business_cover.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/language_toggle.dart';
import '../../core/widgets/status_bar_on.dart';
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

  // هذا يقوم بـ البحث فى الاسم و المدينه و العنوان باللغتين، يعنى مثلا Madrid و مدريد الاتنين يطلعوا نفس المكان
  bool _matches(Business b) {
    if (_search.isEmpty) return true;
    final q = _search.toLowerCase();
    return [b.name, b.city, b.address, b.nameEn, b.cityEn, b.addressEn]
        .any((field) => field != null && field.toLowerCase().contains(q));
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final businesses = ref.watch(businessesProvider(_type));

    return Scaffold(
      body: RefreshIndicator(
        // السحب لتحت = نجيب البيانات من جديد
        onRefresh: () => ref.refresh(businessesProvider(_type).future),
        child: ListView(padding: EdgeInsets.zero, children: [
          _header(l, theme),
          // الارتفاع ده بيسيب مكان لنص خانه البحث اللى نازل تحت الهيدر
          const SizedBox(height: 18),
          _tabs(l),
          const Divider(),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
            child: AsyncView(
              value: businesses,
              onRetry: () => ref.invalidate(businessesProvider(_type)),
              builder: (list) {
                // البحث بيحصل على الموبايل (مش طلب جديد للسيرفر) لأن العدد صغير
                final filtered = list.where(_matches).toList();
                if (filtered.isEmpty) {
                  return EmptyView(icon: Icons.search_off_rounded, message: l.noPlaces, hint: l.noPlacesHint);
                }
                return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(l.places(filtered.length), style: TextStyle(color: theme.colorScheme.onSurfaceVariant)),
                  const SizedBox(height: 12),
                  for (final b in filtered) _BusinessCard(business: b),
                ]);
              },
            ),
          ),
        ]),
      ),
    );
  }

  Widget _header(L10n l, ThemeData theme) {
    final scheme = theme.colorScheme;
    return Stack(children: [
      // الخلفيه الكحلى بتقف قبل نهايه خانه البحث عشان الخانه تبان نازله عليها
      Positioned.fill(
        bottom: 28,
        child: StatusBarOn(background: Brightness.dark, child: ColoredBox(color: AppTheme.palette.deep)),
      ),
      Padding(
        padding: EdgeInsets.fromLTRB(20, MediaQuery.paddingOf(context).top + 16, 20, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Wordmark(), LanguageToggle()]),
          const SizedBox(height: 22),
          Text(l.tagline, style: theme.textTheme.headlineMedium?.copyWith(color: Colors.white)),
          const SizedBox(height: 22),
          Material(
            color: scheme.surface,
            elevation: 6,
            shadowColor: Colors.black.withAlpha(70),
            borderRadius: BorderRadius.circular(99),
            child: TextField(
              textAlignVertical: TextAlignVertical.center,
              textInputAction: TextInputAction.search,
              onChanged: (v) => setState(() => _search = v.trim()),
              decoration: InputDecoration(
                hintText: l.searchHint,
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: const EdgeInsetsDirectional.fromSTEB(22, 18, 8, 18),
                suffixIcon: Padding(
                  padding: const EdgeInsets.all(6),
                  child: CircleAvatar(
                    radius: 22,
                    backgroundColor: scheme.primary,
                    child: Icon(Icons.search_rounded, color: scheme.onPrimary),
                  ),
                ),
              ),
            ),
          ),
        ]),
      ),
    ]);
  }

  // هو صف التبويبات، بيتقسم بالتساوى على عرض الشاشه، و لو الشاشه صغيره بيتسحب بالعرض
  Widget _tabs(L10n l) => LayoutBuilder(builder: (context, box) {
        const side = 12.0;
        final width = math.max(56.0, (box.maxWidth - side * 2) / (BusinessType.values.length + 1));
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: side),
          child: Row(children: [
            _tab(null, l.all, Icons.grid_view_rounded, width),
            for (final t in BusinessType.values) _tab(t, l.businessType(t), t.icon, width),
          ]),
        );
      });

  // هو تبويب نوع المكان، ايقونه فوق و الاسم تحت و خط بلون ال primary تحت المختار
  Widget _tab(BusinessType? type, String label, IconData icon, double width) {
    final scheme = Theme.of(context).colorScheme;
    final selected = _type == type;
    final color = selected ? scheme.primary : scheme.onSurfaceVariant;
    return SizedBox(
      width: width,
      child: Semantics(
        selected: selected,
        button: true,
        child: InkWell(
          onTap: () => setState(() => _type = type),
          child: Container(
            padding: const EdgeInsets.only(top: 8, bottom: 10),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(width: 3, color: selected ? scheme.primary : Colors.transparent)),
            ),
            child: Column(children: [
              Icon(icon, size: 24, color: color),
              const SizedBox(height: 6),
              Text(label, maxLines: 1, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: color)),
            ]),
          ),
        ),
      ),
    );
  }
}

class _BusinessCard extends StatelessWidget {
  const _BusinessCard({required this.business});
  final Business business;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final b = business;
    return Padding(
      padding: const EdgeInsets.only(bottom: 26),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => context.push('/business/${b.id}'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: AspectRatio(
              aspectRatio: 1.65,
              child: Stack(fit: StackFit.expand, children: [
                BusinessCover(type: b.type, imageUrl: b.imageUrl),
                PositionedDirectional(
                  top: 12,
                  start: 12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(color: scheme.tertiary, borderRadius: BorderRadius.circular(99)),
                    child: Text(
                      l.businessTypeOne(b.type),
                      style: TextStyle(color: scheme.onTertiary, fontSize: 12, fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ]),
            ),
          ),
          const SizedBox(height: 12),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(l.pick(b.name, b.nameEn), style: theme.textTheme.titleMedium),
                const SizedBox(height: 2),
                Text(
                  l.fullAddress(b),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
              ]),
            ),
            const SizedBox(width: 12),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              RatingLabel(business: b),
              if (b.minPrice != null)
                Text.rich(TextSpan(
                  text: '${l.from} ',
                  style: TextStyle(color: scheme.onSurfaceVariant),
                  children: [
                    TextSpan(
                      text: l.money(b.minPrice!, b.currency),
                      style: TextStyle(color: scheme.onSurface, fontWeight: FontWeight.w700),
                    ),
                  ],
                )),
            ]),
          ]),
        ]),
      ),
    );
  }
}

// هى نجمه و متوسط التقييم، و لو المكان لسه مالوش تقييمات بتظهر كلمه New
class RatingLabel extends StatelessWidget {
  const RatingLabel({super.key, required this.business, this.showCount = false});
  final Business business;
  final bool showCount;

  @override
  Widget build(BuildContext context) {
    final b = business;
    final text = b.ratingCount == 0
        ? context.l10n.newPlace
        : '${b.ratingAvg.toStringAsFixed(1)}${showCount ? ' (${b.ratingCount})' : ''}';
    return Row(mainAxisSize: MainAxisSize.min, children: [
      const Icon(Icons.star_rounded, size: 18, color: AppTheme.star),
      const SizedBox(width: 3),
      Text(text, style: const TextStyle(fontWeight: FontWeight.w600)),
    ]);
  }
}
