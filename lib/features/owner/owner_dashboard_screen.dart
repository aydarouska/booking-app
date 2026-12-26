import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/l10n.dart';
import '../../core/theme/app_theme.dart';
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
    final l = context.l10n;
    final businesses = ref.watch(ownerBusinessesProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(l.dashboard),
        actions: [
          IconButton(
            tooltip: l.addPlace,
            icon: const Icon(Icons.add_business_outlined),
            onPressed: () => context.push('/owner/new'),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: AsyncView(
        value: businesses,
        onRetry: () => ref.invalidate(ownerBusinessesProvider),
        builder: (list) {
          if (list.isEmpty) {
            return EmptyView(
              icon: Icons.storefront_outlined,
              message: l.noOwnedPlaces,
              hint: l.noOwnedPlacesHint,
              action: FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size(180, 48)),
                onPressed: () => context.push('/owner/new'),
                child: Text(l.addPlace),
              ),
            );
          }
          // لو المكان المختار اتمسح أو أول مرة → أول مكان
          final business = list.firstWhere((b) => b.id == _businessId, orElse: () => list.first);
          return _body(list, business);
        },
      ),
    );
  }

  Widget _body(List<Business> list, Business business) {
    final stats = ref.watch(statsProvider((businessId: business.id, days: _days)));
    final dayKey = DateTime(_day.year, _day.month, _day.day);
    final dayBookings = ref.watch(ownerDayBookingsProvider((businessId: business.id, day: dayKey, timezone: business.timezone)));

    final l = context.l10n;
    final theme = Theme.of(context);
    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(statsProvider);
        ref.invalidate(ownerDayBookingsProvider);
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
        children: [
          if (list.length > 1)
            DropdownButtonFormField<String>(
              initialValue: business.id,
              isExpanded: true,
              decoration: InputDecoration(labelText: l.place),
              items: [
                for (final b in list) DropdownMenuItem(value: b.id, child: Text(l.pick(b.name, b.nameEn))),
              ],
              onChanged: (v) => setState(() => _businessId = v),
            )
          else
            Text(l.pick(business.name, business.nameEn), style: theme.textTheme.titleMedium),
          const SizedBox(height: 14),
          SegmentedButton<int>(
            showSelectedIcon: false,
            segments: [
              for (final d in const [7, 30, 90]) ButtonSegment(value: d, label: Text(l.rangeLabel(d))),
            ],
            selected: {_days},
            onSelectionChanged: (s) => setState(() => _days = s.first),
          ),
          const SizedBox(height: 16),
          AsyncView(value: stats, onRetry: () => ref.invalidate(statsProvider), builder: (s) => _StatsSection(stats: s, currency: business.currency)),
          const SizedBox(height: 28),

          // ---------- حجوزات يوم ----------
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(l.schedule, style: theme.textTheme.titleLarge),
                Text(l.day(_day), style: TextStyle(color: theme.colorScheme.onSurfaceVariant)),
              ]),
            ),
            IconButton.outlined(
              tooltip: l.pickDay,
              icon: const Icon(Icons.calendar_month_outlined),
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
          const SizedBox(height: 12),
          AsyncView(
            value: dayBookings,
            onRetry: () => ref.invalidate(ownerDayBookingsProvider),
            builder: (items) => items.isEmpty
                ? Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(l.noBookingsThatDay, style: TextStyle(color: theme.colorScheme.onSurfaceVariant)),
                  )
                : Column(children: [for (final b in items) _OwnerBookingTile(booking: b)]),
          ),
          const SizedBox(height: 20),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(50)),
            icon: const Icon(Icons.add_rounded),
            label: Text(l.addService),
            onPressed: () => _addService(business),
          ),
        ],
      ),
    );
  }

  Future<void> _addService(Business business) async {
    final l = context.l10n;
    final name = TextEditingController();
    final duration = TextEditingController(text: '30');
    final price = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.addService),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: name, decoration: InputDecoration(labelText: l.serviceName)),
          const SizedBox(height: 8),
          TextField(controller: duration, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: l.durationMin)),
          const SizedBox(height: 8),
          TextField(controller: price, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: l.priceIn(business.currency))),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l.cancel)),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(80, 40)),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l.save),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final d = int.tryParse(duration.text);
    final p = double.tryParse(price.text);
    if (name.text.trim().isEmpty || d == null || p == null) {
      if (mounted) showSnack(context, l.serviceInvalid);
      return;
    }
    try {
      await ref.read(ownerRepoProvider).addService(businessId: business.id, name: name.text.trim(), durationMinutes: d, price: p);
      ref.invalidate(servicesProvider(business.id));
      if (mounted) showSnack(context, l.serviceAdded);
    } catch (e) {
      if (mounted) showSnack(context, context.l10n.error(e));
    }
  }
}

// =====================================================================
// كروت الأرقام + الرسوم البيانية
// =====================================================================
class _StatsSection extends StatelessWidget {
  const _StatsSection({required this.stats, required this.currency});
  final BusinessStats stats;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final s = stats;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      // الايراد هو اهم رقم لـ صاحب المكان، فبياخد كارت كحلى بعرض الشاشه
      Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(color: AppTheme.palette.deep, borderRadius: BorderRadius.circular(20)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(l.statRevenue, style: TextStyle(color: Colors.white.withAlpha(210))),
          const SizedBox(height: 4),
          Text(
            l.money(s.revenue, currency),
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(color: Colors.white, fontSize: 32),
          ),
        ]),
      ),
      const SizedBox(height: 10),
      // IntrinsicHeight: عشان التلات كروت يبقوا نفس الطول حتى لو اسم واحد فيهم نزل سطرين
      IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(child: _StatCard(label: l.statBookings, value: '${s.total}')),
          const SizedBox(width: 10),
          Expanded(
            child: _StatCard(
              label: l.statNoShow,
              // * 100 وtoStringAsFixed(0) = 0.125 → "13%"
              value: '${(s.noShowRate * 100).toStringAsFixed(0)}%',
              color: s.noShowRate > 0.15 ? Theme.of(context).colorScheme.error : null,
            ),
          ),
          const SizedBox(width: 10),
          // ⭐ الرقم اللي بيبيع الميزة: مواعيد كانت هتضيع واتنقذت
          Expanded(child: _StatCard(label: l.statSaved, value: '${s.savedByWaitlist}')),
        ]),
      ),
      const SizedBox(height: 10),
      _ChartCard(title: l.dailyBookings, child: _DailyChart(points: s.daily)),
      const SizedBox(height: 10),
      _ChartCard(title: l.peakHours, child: _PeakHoursChart(points: s.peakHours)),
      if (s.byService.isNotEmpty) ...[
        const SizedBox(height: 28),
        Text(l.topServices, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 4),
        for (final row in s.byService.take(5))
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(children: [
              Expanded(child: Text(l.pick(row.name, row.nameEn), style: Theme.of(context).textTheme.titleSmall)),
              Text(
                l.bookingsCount(row.count),
                style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
              ),
            ]),
          ),
      ],
    ]);
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.label, required this.value, this.color});
  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      margin: EdgeInsets.zero,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(fontSize: 13, height: 1.3, color: theme.colorScheme.onSurfaceVariant)),
          const SizedBox(height: 8),
          Text(value, style: theme.textTheme.titleLarge?.copyWith(color: color)),
        ],
      ),
    );
  }
}

// هو كارت موحد لـ اى رسم بيانى بعنوان فوقه
class _ChartCard extends StatelessWidget {
  const _ChartCard({required this.title, required this.child});
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => AppCard(
        margin: EdgeInsets.zero,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(title, style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 18),
          // الوقت بيتقرا من الشمال لليمين فى الرسم حتى لو التطبيق عربى
          SizedBox(height: 170, child: Directionality(textDirection: TextDirection.ltr, child: child)),
        ]),
      );
}

// شكل الرقم اللى بيظهر لما المستخدم يلمس الرسم
const _tooltipStyle = TextStyle(color: Colors.white, fontWeight: FontWeight.w700);

class _DailyChart extends StatelessWidget {
  const _DailyChart({required this.points});
  final List<({DateTime day, int count})> points;

  @override
  Widget build(BuildContext context) {
    if (points.isEmpty) return Center(child: Text(context.l10n.noData));
    final color = Theme.of(context).colorScheme.primary;
    // الرسم بيحتاج x رقم: بنستخدم ترتيب النقطة (0، 1، 2...) ونكتب التاريخ تحتها
    final spots = [for (var i = 0; i < points.length; i++) FlSpot(i.toDouble(), points[i].count.toDouble())];
    // نكتب تاريخ كل كام نقطة بس عشان مايتزحموش: لو 30 نقطة → كل 6 نقط تاريخ
    final labelEvery = math.max(1, (points.length / 5).ceil());

    return LineChart(LineChartData(
      lineTouchData: LineTouchData(
        touchTooltipData: LineTouchTooltipData(
          getTooltipColor: (_) => AppTheme.palette.deep,
          fitInsideHorizontally: true,
          fitInsideVertically: true,
          getTooltipItems: (spots) => [
            for (final s in spots) LineTooltipItem('${s.y.toInt()}', _tooltipStyle),
          ],
        ),
      ),
      minY: 0,
      gridData: const FlGridData(show: true, drawVerticalLine: false),
      borderData: FlBorderData(show: false),
      titlesData: FlTitlesData(
        topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: true, reservedSize: 28, interval: 1)),
        bottomTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 28,
            interval: 1,
            getTitlesWidget: (value, meta) {
              final i = value.toInt();
              // نتجاهل القيم اللي مش أرقام صحيحة أو برا الحدود أو مش من النقط اللي هنكتبها
              if (value != i || i < 0 || i >= points.length || i % labelEvery != 0) return const SizedBox.shrink();
              return Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text('${points[i].day.day}/${points[i].day.month}', style: const TextStyle(fontSize: 11)),
              );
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
          // لو فيه يوم واحد بس مفيش خط يترسم، فبنعرض نقطه مكانه
          dotData: FlDotData(show: points.length == 1),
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
    if (points.isEmpty) return Center(child: Text(context.l10n.noData));
    final l = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    // أعلى عمود بلون مختلف عشان صاحب المكان يشوف ساعة الذروة على طول
    final maxCount = points.map((p) => p.count).reduce(math.max);

    return BarChart(BarChartData(
      barTouchData: BarTouchData(
        touchTooltipData: BarTouchTooltipData(
          getTooltipColor: (_) => AppTheme.palette.deep,
          fitInsideVertically: true,
          getTooltipItem: (_, __, rod, ___) => BarTooltipItem('${rod.toY.toInt()}', _tooltipStyle),
        ),
      ),
      gridData: const FlGridData(show: false),
      borderData: FlBorderData(show: false),
      titlesData: FlTitlesData(
        topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: true, reservedSize: 28, interval: 1)),
        bottomTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 28,
            // x هنا هو الساعة نفسها (0-23)، فبنحولها لشكل 12 ساعة: 13 → "1pm"
            getTitlesWidget: (value, meta) {
              return Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  l.hour(value.toInt()),
                  textDirection: l.isAr ? TextDirection.rtl : TextDirection.ltr,
                  style: const TextStyle(fontSize: 11),
                ),
              );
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
              color: p.count == maxCount ? scheme.primary : scheme.tertiary,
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
    final l = context.l10n;
    final theme = Theme.of(context);
    final muted = TextStyle(color: theme.colorScheme.onSurfaceVariant);
    final owner = ref.read(ownerRepoProvider);
    final actions = <Widget>[
      if (b.status == BookingStatus.pendingDeposit)
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(64, 44)),
          onPressed: () => _run(context, ref, () => owner.confirmDeposit(b.id)),
          child: Text(l.confirmDeposit),
        ),
      // "جه" و"ماجاش" بيظهروا بس بعد ما الميعاد يبدأ (نفس شرط السيرفر)
      if (b.status.isActive && started) ...[
        OutlinedButton(
          onPressed: () => _run(context, ref, () => owner.setStatus(b.id, BookingStatus.completed)),
          child: Text(l.showedUp),
        ),
        OutlinedButton(
          onPressed: () => _run(context, ref, () => owner.setStatus(b.id, BookingStatus.noShow)),
          child: Text(l.didNotShow),
        ),
      ],
      if (b.status.isActive && !started)
        OutlinedButton(
          onPressed: () => _run(context, ref, () => ref.read(bookingRepoProvider).cancel(b.id)),
          child: Text(l.cancelBooking),
        ),
    ];

    return AppCard(
      margin: const EdgeInsets.only(bottom: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(l.time(b.startsAt), style: theme.textTheme.titleMedium),
              const SizedBox(height: 2),
              Text(
                '${l.pick(b.customerName, b.customerNameEn)}  ·  ${l.pick(b.serviceName, b.serviceNameEn)}',
              ),
            ]),
          ),
          StatusPill(label: l.bookingStatus(b.status), color: b.status.color),
        ]),
        if (b.customerPhone != null) Text(b.customerPhone!, style: muted, textDirection: TextDirection.ltr),
        if (b.notes != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(b.notes!)),
        if (b.depositAmount > 0) Text(l.depositLine(l.money(b.depositAmount, b.currency), b.depositPaid), style: muted),
        if (b.source == 'waitlist') Text(l.fromWaitlist, style: muted),
        if (actions.isNotEmpty) ...[const SizedBox(height: 12), Wrap(spacing: 8, runSpacing: 8, children: actions)],
      ]),
    );
  }

  Future<void> _run(BuildContext context, WidgetRef ref, Future<void> Function() action) async {
    try {
      await action();
      ref.invalidate(ownerDayBookingsProvider);
      ref.invalidate(statsProvider);
    } catch (e) {
      if (context.mounted) showSnack(context, context.l10n.error(e));
    }
  }
}
