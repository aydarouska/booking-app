import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/utils/formatters.dart';
import '../../core/widgets/common.dart';
import '../../data/models/booking.dart';
import '../../data/models/business.dart';
import '../../data/models/misc_models.dart';
import '../../providers/providers.dart';

/// لوحة تحكم صاحب المكان: إحصائيات + رسوم بيانية + حجوزات اليوم
class OwnerDashboardScreen extends ConsumerStatefulWidget {
  const OwnerDashboardScreen({super.key});

  @override
  ConsumerState<OwnerDashboardScreen> createState() => _OwnerDashboardScreenState();
}

class _OwnerDashboardScreenState extends ConsumerState<OwnerDashboardScreen> {
  String? _businessId;
  int _days = 30;
  DateTime _day = DateTime.now();

  @override
  Widget build(BuildContext context) {
    final businesses = ref.watch(ownerBusinessesProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('لوحة التحكم'),
        actions: [IconButton(tooltip: 'مكان جديد', icon: const Icon(Icons.add_business), onPressed: () => context.push('/owner/new'))],
      ),
      body: AsyncView(
        value: businesses,
        onRetry: () => ref.invalidate(ownerBusinessesProvider),
        builder: (list) {
          if (list.isEmpty) {
            return EmptyView(
              icon: Icons.storefront,
              message: 'لسه ماضفتش مكانك',
              action: FilledButton.icon(
                icon: const Icon(Icons.add),
                label: const Text('ضيف مكانك'),
                onPressed: () => context.push('/owner/new'),
              ),
            );
          }
          // لو المكان المختار اتمسح أو أول مرة → أول مكان
          final business = list.firstWhere((b) => b.id == _businessId, orElse: () => list.first);
          return _body(list, business);
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.add),
        label: const Text('خدمة'),
        onPressed: () {
          final list = ref.read(ownerBusinessesProvider).valueOrNull;
          if (list == null || list.isEmpty) return;
          _addService(list.firstWhere((b) => b.id == _businessId, orElse: () => list.first));
        },
      ),
    );
  }

  Widget _body(List<Business> list, Business business) {
    final stats = ref.watch(statsProvider((businessId: business.id, days: _days)));
    final dayKey = DateTime(_day.year, _day.month, _day.day);
    final dayBookings = ref.watch(ownerDayBookingsProvider((businessId: business.id, day: dayKey)));

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(statsProvider);
        ref.invalidate(ownerDayBookingsProvider);
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        children: [
          if (list.length > 1)
            DropdownButtonFormField<String>(
              value: business.id,
              decoration: const InputDecoration(labelText: 'المكان'),
              items: [for (final b in list) DropdownMenuItem(value: b.id, child: Text(b.name))],
              onChanged: (v) => setState(() => _businessId = v),
            ),
          const SizedBox(height: 8),
          SegmentedButton<int>(
            segments: const [
              ButtonSegment(value: 7, label: Text('أسبوع')),
              ButtonSegment(value: 30, label: Text('شهر')),
              ButtonSegment(value: 90, label: Text('3 شهور')),
            ],
            selected: {_days},
            onSelectionChanged: (s) => setState(() => _days = s.first),
          ),
          const SizedBox(height: 12),
          AsyncView(value: stats, builder: (s) => _StatsSection(stats: s)),
          const SizedBox(height: 16),

          // ---------- حجوزات يوم ----------
          Row(children: [
            Expanded(child: Text('حجوزات ${Fmt.day(_day)}', style: Theme.of(context).textTheme.titleMedium)),
            IconButton(
              icon: const Icon(Icons.calendar_month),
              onPressed: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: _day,
                  firstDate: DateTime.now().subtract(const Duration(days: 365)),
                  lastDate: DateTime.now().add(const Duration(days: 60)),
                );
                if (picked != null) setState(() => _day = picked);
              },
            ),
          ]),
          AsyncView(
            value: dayBookings,
            builder: (items) => items.isEmpty
                ? const Padding(padding: EdgeInsets.all(16), child: Text('مفيش حجوزات اليوم ده'))
                : Column(children: [for (final b in items) _OwnerBookingTile(booking: b)]),
          ),
        ],
      ),
    );
  }

  Future<void> _addService(Business business) async {
    final name = TextEditingController();
    final duration = TextEditingController(text: '30');
    final price = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('خدمة جديدة'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: name, decoration: const InputDecoration(labelText: 'اسم الخدمة')),
          const SizedBox(height: 8),
          TextField(controller: duration, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'المدة بالدقايق')),
          const SizedBox(height: 8),
          TextField(controller: price, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'السعر')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(80, 40)),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final d = int.tryParse(duration.text);
    final p = double.tryParse(price.text);
    if (name.text.trim().isEmpty || d == null || p == null) {
      if (mounted) showSnack(context, 'اكتب الاسم والمدة والسعر صح');
      return;
    }
    try {
      await ref.read(ownerRepoProvider).addService(businessId: business.id, name: name.text.trim(), durationMinutes: d, price: p);
      ref.invalidate(servicesProvider(business.id));
      if (mounted) showSnack(context, 'اتضافت الخدمة ✅');
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e));
    }
  }
}

// =====================================================================
// كروت الأرقام + الرسوم البيانية
// =====================================================================
class _StatsSection extends StatelessWidget {
  const _StatsSection({required this.stats});
  final BusinessStats stats;

  @override
  Widget build(BuildContext context) {
    final s = stats;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      // GridView جوه ListView: shrinkWrap + NeverScrollable عشان مايتخانقوش على السكرول
      GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        childAspectRatio: 1.7,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        children: [
          _StatCard(icon: Icons.event, label: 'الحجوزات', value: '${s.total}'),
          _StatCard(icon: Icons.payments, label: 'الإيراد', value: Fmt.money(s.revenue)),
          _StatCard(
            icon: Icons.person_off,
            label: 'نسبة الغياب',
            // * 100 وtoStringAsFixed(0) = 0.125 → "13%"
            value: '${(s.noShowRate * 100).toStringAsFixed(0)}%',
            color: s.noShowRate > 0.15 ? Colors.red : null,
          ),
          // ⭐ الرقم اللي بيبيع الميزة: مواعيد كانت هتضيع واتنقذت
          _StatCard(
            icon: Icons.shield,
            label: 'مواعيد اتنقذت',
            value: '${s.savedByWaitlist}',
            sub: s.savedRevenue > 0 ? Fmt.money(s.savedRevenue) : null,
            color: Colors.green,
          ),
        ],
      ),
      const SizedBox(height: 16),
      Text('الحجوزات يوم بيوم', style: Theme.of(context).textTheme.titleSmall),
      const SizedBox(height: 8),
      SizedBox(height: 180, child: _DailyChart(points: s.daily)),
      const SizedBox(height: 16),
      Text('أوقات الذروة', style: Theme.of(context).textTheme.titleSmall),
      const SizedBox(height: 8),
      SizedBox(height: 180, child: _PeakHoursChart(points: s.peakHours)),
      if (s.byService.isNotEmpty) ...[
        const SizedBox(height: 16),
        Text('الأكتر طلباً', style: Theme.of(context).textTheme.titleSmall),
        for (final row in s.byService.take(5))
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: Text(row.name),
            trailing: Text('${row.count} حجز'),
          ),
      ],
    ]);
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.icon, required this.label, required this.value, this.sub, this.color});
  final IconData icon;
  final String label;
  final String value;
  final String? sub;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? Theme.of(context).colorScheme.primary;
    return AppCard(
      padding: const EdgeInsets.all(12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
        Row(children: [Icon(icon, size: 18, color: c), const SizedBox(width: 6), Text(label)]),
        const SizedBox(height: 4),
        FittedBox(child: Text(value, style: Theme.of(context).textTheme.headlineSmall?.copyWith(color: c))),
        if (sub != null) Text(sub!, style: const TextStyle(fontSize: 12)),
      ]),
    );
  }
}

class _DailyChart extends StatelessWidget {
  const _DailyChart({required this.points});
  final List<({DateTime day, int count})> points;

  @override
  Widget build(BuildContext context) {
    if (points.isEmpty) return const Center(child: Text('مفيش بيانات لسه'));
    final color = Theme.of(context).colorScheme.primary;
    // الرسم بيحتاج x رقم: بنستخدم ترتيب النقطة (0، 1، 2...) ونكتب التاريخ تحتها
    final spots = [for (var i = 0; i < points.length; i++) FlSpot(i.toDouble(), points[i].count.toDouble())];
    // نكتب تاريخ كل كام نقطة بس عشان مايتزحموش: لو 30 نقطة → كل 6 نقط تاريخ
    final labelEvery = math.max(1, (points.length / 5).ceil());

    return LineChart(LineChartData(
      minY: 0,
      gridData: const FlGridData(show: true, drawVerticalLine: false),
      borderData: FlBorderData(show: false),
      titlesData: FlTitlesData(
        topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: true, reservedSize: 28)),
        bottomTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 24,
            interval: 1,
            getTitlesWidget: (value, meta) {
              final i = value.toInt();
              // نتجاهل القيم اللي مش أرقام صحيحة أو برا الحدود أو مش من النقط اللي هنكتبها
              if (value != i || i < 0 || i >= points.length || i % labelEvery != 0) return const SizedBox.shrink();
              return Text(DateFormat('d/M').format(points[i].day), style: const TextStyle(fontSize: 10));
            },
          ),
        ),
      ),
      lineBarsData: [
        LineChartBarData(
          spots: spots,
          isCurved: true,
          // preventCurveOverShooting: يمنع المنحنى إنه ينزل تحت الصفر بين نقطتين
          preventCurveOverShooting: true,
          color: color,
          barWidth: 3,
          dotData: const FlDotData(show: false),
          belowBarData: BarAreaData(show: true, color: color.withAlpha(40)),
        ),
      ],
    ));
  }
}

class _PeakHoursChart extends StatelessWidget {
  const _PeakHoursChart({required this.points});
  final List<({int hour, int count})> points;

  @override
  Widget build(BuildContext context) {
    if (points.isEmpty) return const Center(child: Text('مفيش بيانات لسه'));
    final scheme = Theme.of(context).colorScheme;
    // أعلى عمود بلون مختلف عشان صاحب المكان يشوف ساعة الذروة على طول
    final maxCount = points.map((p) => p.count).reduce(math.max);

    return BarChart(BarChartData(
      gridData: const FlGridData(show: false),
      borderData: FlBorderData(show: false),
      titlesData: FlTitlesData(
        topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: true, reservedSize: 28)),
        bottomTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 24,
            // x هنا هو الساعة نفسها (0-23)، فبنحولها لشكل 12 ساعة: 13 → "1م"
            getTitlesWidget: (value, meta) {
              final h = value.toInt();
              final h12 = h % 12 == 0 ? 12 : h % 12;
              return Text('$h12${h < 12 ? 'ص' : 'م'}', style: const TextStyle(fontSize: 10));
            },
          ),
        ),
      ),
      barGroups: [
        for (final p in points)
          BarChartGroupData(x: p.hour, barRods: [
            BarChartRodData(
              toY: p.count.toDouble(),
              width: 14,
              borderRadius: BorderRadius.circular(4),
              color: p.count == maxCount ? scheme.tertiary : scheme.primary,
            ),
          ]),
      ],
    ));
  }
}

// =====================================================================
// كارت حجز في لوحة التحكم + أزرار (جه / ماجاش / أكّد العربون)
// =====================================================================
class _OwnerBookingTile extends ConsumerWidget {
  const _OwnerBookingTile({required this.booking});
  final Booking booking;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final b = booking;
    final started = !b.startsAt.isAfter(DateTime.now());
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text(Fmt.time(b.startsAt), style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(width: 8),
          Expanded(child: Text('${b.customerName ?? ''} • ${b.serviceName ?? ''}')),
          Chip(
            label: Text(b.status.label, style: const TextStyle(color: Colors.white, fontSize: 12)),
            backgroundColor: b.status.color,
            visualDensity: VisualDensity.compact,
          ),
        ]),
        if (b.customerPhone != null) Text('📞 ${b.customerPhone}'),
        if (b.notes != null) Text('📝 ${b.notes}'),
        if (b.depositAmount > 0) Text('العربون: ${Fmt.money(b.depositAmount)} ${b.depositPaid ? '✅ اتدفع' : '⏳ مااتدفعش'}'),
        if (b.source == 'waitlist') const Text('🛡️ اتنقذ من قائمة الانتظار'),
        Wrap(spacing: 8, children: [
          if (b.status == BookingStatus.pendingDeposit)
            OutlinedButton(onPressed: () => _run(context, ref, () => ref.read(ownerRepoProvider).confirmDeposit(b.id)), child: const Text('أكّد العربون')),
          // "جه" و"ماجاش" بيظهروا بس بعد ما الميعاد يبدأ (نفس شرط السيرفر)
          if (b.status.isActive && started) ...[
            OutlinedButton(
              onPressed: () => _run(context, ref, () => ref.read(ownerRepoProvider).setStatus(b.id, BookingStatus.completed)),
              child: const Text('جه ✅'),
            ),
            OutlinedButton(
              onPressed: () => _run(context, ref, () => ref.read(ownerRepoProvider).setStatus(b.id, BookingStatus.noShow)),
              child: const Text('ماجاش ❌'),
            ),
          ],
          if (b.status.isActive && !started)
            TextButton(onPressed: () => _run(context, ref, () => ref.read(bookingRepoProvider).cancel(b.id)), child: const Text('إلغاء')),
        ]),
      ]),
    );
  }

  Future<void> _run(BuildContext context, WidgetRef ref, Future<void> Function() action) async {
    try {
      await action();
      ref.invalidate(ownerDayBookingsProvider);
      ref.invalidate(statsProvider);
    } catch (e) {
      if (context.mounted) showSnack(context, friendlyError(e));
    }
  }
}
