import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:table_calendar/table_calendar.dart';

import '../../core/services/notification_service.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/common.dart';
import '../../data/models/booking.dart';
import '../../data/models/business.dart';
import '../../data/models/misc_models.dart';
import '../../data/repositories/repositories.dart';
import '../../domain/reliability.dart';
import '../../domain/slot_grouping.dart';
import '../../providers/providers.dart';

/// شاشة الحجز: اختيار (الدكتور/الكوافير/الملعب) ← اليوم ← الميعاد ← تأكيد
class BookingScreen extends ConsumerStatefulWidget {
  const BookingScreen({super.key, required this.businessId, required this.serviceId});
  final String businessId;
  final String serviceId;

  @override
  ConsumerState<BookingScreen> createState() => _BookingScreenState();
}

class _BookingScreenState extends ConsumerState<BookingScreen> {
  // بنشيل الساعة من التاريخ (يوم بس) عشان الـ provider يتعرف إنه نفس الطلب ويستخدم الـ cache
  DateTime _day = _dateOnly(DateTime.now());
  String? _resourceId;

  static DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  @override
  Widget build(BuildContext context) {
    final business = ref.watch(businessProvider(widget.businessId));
    final services = ref.watch(servicesProvider(widget.businessId));
    final resources = ref.watch(resourcesProvider(widget.businessId));

    return Scaffold(
      appBar: AppBar(title: const Text('اختار ميعادك')),
      body: AsyncView(
        value: business,
        builder: (b) => AsyncView(
          value: services,
          builder: (svcList) {
            // where(...).firstOrNull: بيرجع null بدل ما يضرب Error لو الخدمة اتمسحت بعد ما العميل فتح الصفحة
            final service = svcList.where((s) => s.id == widget.serviceId).firstOrNull;
            if (service == null) return const EmptyView(icon: Icons.block, message: 'الخدمة دي مش متاحة دلوقتي');
            return AsyncView(
              value: resources,
              builder: (resList) {
                if (resList.isEmpty) return const EmptyView(icon: Icons.block, message: 'المكان لسه مش جاهز للحجز');
                // أول مرة: نختار أول مورد أوتوماتيك
                final resourceId = _resourceId ?? resList.first.id;
                return _buildBody(b, service, resList, resourceId);
              },
            );
          },
        ),
      ),
    );
  }

  Widget _buildBody(Business b, Service service, List<Resource> resList, String resourceId) {
    final slots = ref.watch(slotsProvider((resourceId: resourceId, serviceId: service.id, date: _day)));
    final scheme = Theme.of(context).colorScheme;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        AppCard(
          child: Row(children: [
            Icon(b.type.icon, color: scheme.primary),
            const SizedBox(width: 8),
            Expanded(child: Text('${service.name} — ${b.name}', style: Theme.of(context).textTheme.titleMedium)),
            Text(Fmt.money(service.price)),
          ]),
        ),

        // لو فيه أكتر من دكتور/كوافير/ملعب، العميل يختار
        if (resList.length > 1) ...[
          const SizedBox(height: 8),
          Text('اختار ${b.type.resourceLabel}'),
          Wrap(spacing: 8, children: [
            for (final r in resList)
              ChoiceChip(
                label: Text(r.name),
                selected: r.id == resourceId,
                onSelected: (_) => setState(() => _resourceId = r.id),
              ),
          ]),
        ],

        const SizedBox(height: 8),
        TableCalendar(
          locale: 'ar',
          firstDay: _dateOnly(DateTime.now()),
          // الحجز متاح لـ 30 يوم قدام بس
          lastDay: _dateOnly(DateTime.now()).add(const Duration(days: 30)),
          focusedDay: _day,
          calendarFormat: CalendarFormat.twoWeeks,
          availableCalendarFormats: const {CalendarFormat.twoWeeks: 'أسبوعين'},
          // السبت أول الأسبوع زي المعتاد في مصر
          startingDayOfWeek: StartingDayOfWeek.saturday,
          selectedDayPredicate: (d) => isSameDay(d, _day),
          onDaySelected: (selected, _) => setState(() => _day = _dateOnly(selected)),
          headerStyle: const HeaderStyle(titleCentered: true, formatButtonVisible: false),
          calendarStyle: CalendarStyle(
            selectedDecoration: BoxDecoration(color: scheme.primary, shape: BoxShape.circle),
            todayDecoration: BoxDecoration(color: scheme.primaryContainer, shape: BoxShape.circle),
            todayTextStyle: TextStyle(color: scheme.onPrimaryContainer),
          ),
        ),
        const Divider(),
        Text(Fmt.day(_day), style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),

        AsyncView(
          value: slots,
          onRetry: () => ref.invalidate(slotsProvider),
          builder: (list) {
            if (list.isEmpty) {
              // ⭐ مفيش مواعيد؟ بدل ما العميل يمشي، نعرض عليه قائمة الانتظار الذكية
              return EmptyView(
                icon: Icons.hourglass_empty,
                message: 'اليوم ده كامل 😕\nادخل قائمة الانتظار، ولو حد لغى هنبعتلك الميعاد أول واحد',
                action: OutlinedButton.icon(
                  icon: const Icon(Icons.playlist_add),
                  label: const Text('ضيفني لقائمة الانتظار'),
                  onPressed: () => _joinWaitlist(b, service, resourceId),
                ),
              );
            }
            final groups = groupSlotsByPeriod(list);
            return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (final entry in groups.entries) ...[
                Padding(
                  padding: const EdgeInsets.only(top: 8, bottom: 4),
                  child: Text(entry.key.label, style: TextStyle(color: scheme.outline)),
                ),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final slot in entry.value)
                    ActionChip(
                      label: Text(Fmt.time(slot.startsAt)),
                      onPressed: () => _confirm(b, service, resourceId, slot),
                    ),
                ]),
              ],
            ]);
          },
        ),
      ],
    );
  }

  Future<void> _joinWaitlist(Business b, Service service, String resourceId) async {
    try {
      await ref.read(bookingRepoProvider).joinWaitlist(
            businessId: b.id,
            serviceId: service.id,
            // resourceId: null = أي حد فاضي ينفع — بيزود فرصة العميل
            resourceId: null,
            date: _day,
          );
      if (mounted) showSnack(context, 'تمام ✅ أول ما ميعاد يفضى هيوصلك إشعار');
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e));
    }
  }

  Future<void> _confirm(Business b, Service service, String resourceId, Slot slot) async {
    final repo = ref.read(bookingRepoProvider);
    // بنجيب العربون المتوقع من السيرفر قبل ما العميل يأكد (شفافية = ثقة)
    DepositPreview preview;
    try {
      preview = await repo.previewDeposit(b.id, service.price);
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e));
      return;
    }
    if (!mounted) return;

    final notes = TextEditingController();
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => Padding(
        // viewInsets.bottom = ارتفاع الكيبورد، عشان الشيت يطلع فوقه
        padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.of(ctx).viewInsets.bottom + 20),
        child: _ConfirmSheet(business: b, service: service, slot: slot, preview: preview, notes: notes),
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      final booking = await repo.book(
        resourceId: resourceId,
        serviceId: service.id,
        startsAt: slot.startsAt,
        notes: notes.text.trim().isEmpty ? null : notes.text.trim(),
      );
      await NotificationService.instance.scheduleBookingReminders(
        bookingId: booking['id'] as String,
        placeName: b.name,
        startsAt: slot.startsAt,
      );
      ref.invalidate(myBookingsProvider);
      if (!mounted) return;
      final needsDeposit = booking['status'] == 'pending_deposit';
      showSnack(
        context,
        needsDeposit ? 'الميعاد محجوز لك 30 دقيقة — ادفع العربون عشان يتأكد' : 'اتحجز ✅ هنفكرك قبل الميعاد',
      );
      context.go('/my-bookings');
    } on SlotTakenException {
      // حد سبقه في نفس اللحظة: نحدّث المواعيد عشان الميعاد ده يختفي
      ref.invalidate(slotsProvider);
      if (mounted) showSnack(context, friendlyError(SlotTakenException()));
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e));
    }
  }
}

class _ConfirmSheet extends StatelessWidget {
  const _ConfirmSheet({
    required this.business,
    required this.service,
    required this.slot,
    required this.preview,
    required this.notes,
  });

  final Business business;
  final Service service;
  final Slot slot;
  final DepositPreview preview;
  final TextEditingController notes;

  @override
  Widget build(BuildContext context) {
    final tier = tierOf(preview.score);
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('تأكيد الحجز', style: Theme.of(context).textTheme.titleLarge, textAlign: TextAlign.center),
      const SizedBox(height: 16),
      _row(Icons.store, business.name),
      _row(Icons.design_services, '${service.name} (${service.durationMinutes} دقيقة)'),
      _row(Icons.schedule, '${Fmt.day(slot.startsAt)} — ${Fmt.time(slot.startsAt)}'),
      _row(Icons.payments_outlined, 'السعر: ${Fmt.money(service.price)}'),
      const SizedBox(height: 12),

      // ⭐ كارت درع الغياب: بيوري العميل درجته وليه عليه عربون أو لأ
      if (business.depositPolicy != DepositPolicy.off)
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            // withAlpha(25) = نفس اللون بس شفاف (25 من 255 ≈ 10%) — بتشتغل على كل نسخ Flutter
            color: tier.color.withAlpha(25),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: tier.color),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(Icons.shield_outlined, color: tier.color),
              const SizedBox(width: 6),
              Text('${tier.label} — درجة التزامك ${preview.score}/100',
                  style: TextStyle(color: tier.color, fontWeight: FontWeight.bold)),
            ]),
            const SizedBox(height: 4),
            Text(preview.deposit == 0 ? tier.hint : 'العربون: ${Fmt.money(preview.deposit)} — ${tier.hint}'),
            if (preview.deposit > 0 && preview.instructions != null) ...[
              const SizedBox(height: 4),
              Text('طريقة الدفع: ${preview.instructions}'),
            ],
          ]),
        ),
      const SizedBox(height: 12),
      TextField(controller: notes, decoration: const InputDecoration(labelText: 'ملاحظة لصاحب المكان (اختياري)')),
      const SizedBox(height: 16),
      FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('أكّد الحجز')),
    ]);
  }

  Widget _row(IconData icon, String text) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [Icon(icon, size: 20), const SizedBox(width: 8), Expanded(child: Text(text))]),
      );
}
