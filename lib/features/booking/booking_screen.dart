import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/l10n.dart';
import '../../core/services/notification_service.dart';
import '../../core/utils/venue_time.dart';
import '../../core/widgets/business_cover.dart';
import '../../core/widgets/common.dart';
import '../../data/models/booking.dart';
import '../../data/models/business.dart';
import '../../data/models/misc_models.dart';
import '../../data/repositories/repositories.dart';
import '../../domain/reliability.dart';
import '../../domain/slot_grouping.dart';
import '../../providers/providers.dart';

// عدد الايام اللى الحجز متاح فيها من النهارده
const _bookingWindowDays = 30;

/// شاشة الحجز: اختيار (الدكتور/الكوافير/الملعب) ← اليوم ← الميعاد ← مراجعة وتأكيد
class BookingScreen extends ConsumerStatefulWidget {
  const BookingScreen({super.key, required this.businessId, required this.serviceId});
  final String businessId;
  final String serviceId;

  @override
  ConsumerState<BookingScreen> createState() => _BookingScreenState();
}

class _BookingScreenState extends ConsumerState<BookingScreen> {
  // بنشيل الساعة من التاريخ (يوم بس) عشان الـ provider يتعرف إنه نفس الطلب ويستخدم الـ cache
  DateTime? _day; // null = النهارده بتوقيت المكان
  String? _resourceId;
  Slot? _slot; // الميعاد اللى العميل اختاره و لسه ماأكدوش
  bool _busy = false;

  static DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  // النهارده بتوقيت المكان، لانه ممكن يكون يوم مختلف عن يوم الموبايل
  DateTime _today(Business b) => _dateOnly(venueTime(DateTime.now(), b.timezone));

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final business = ref.watch(businessProvider(widget.businessId)).valueOrNull;
    final services = ref.watch(servicesProvider(widget.businessId)).valueOrNull;
    final resources = ref.watch(resourcesProvider(widget.businessId)).valueOrNull;

    // where(...).firstOrNull: بيرجع null بدل ما يضرب Error لو الخدمة اتمسحت بعد ما العميل فتح الصفحة
    final service = services?.where((s) => s.id == widget.serviceId).firstOrNull;
    final ready = business != null && service != null && resources != null && resources.isNotEmpty;

    return Scaffold(
      appBar: AppBar(title: Text(l.chooseTime)),
      body: ready ? _body(l, business, service, resources) : _notReady(l, services, resources),
      bottomNavigationBar: ready ? _bottomBar(l, business, service, _resourceId ?? resources.first.id) : null,
    );
  }

  // هذا يقوم بـ عرض التحميل او الخطا او رساله ان الخدمه مش متاحه
  Widget _notReady(L10n l, List<Service>? services, List<Resource>? resources) {
    final error = ref.watch(businessProvider(widget.businessId)).error ??
        ref.watch(servicesProvider(widget.businessId)).error ??
        ref.watch(resourcesProvider(widget.businessId)).error;
    if (error != null) {
      return ErrorView(
        message: l.error(error),
        onRetry: () {
          ref.invalidate(businessProvider(widget.businessId));
          ref.invalidate(servicesProvider(widget.businessId));
          ref.invalidate(resourcesProvider(widget.businessId));
        },
      );
    }
    if (services == null || resources == null) return const Center(child: CircularProgressIndicator());
    if (resources.isEmpty) return EmptyView(icon: Icons.event_busy_outlined, message: l.placeNotReady);
    if (services.every((s) => s.id != widget.serviceId)) {
      return EmptyView(icon: Icons.event_busy_outlined, message: l.serviceUnavailable);
    }
    return const Center(child: CircularProgressIndicator());
  }

  Widget _body(L10n l, Business b, Service service, List<Resource> resources) {
    final theme = Theme.of(context);
    // أول مرة: نختار أول مورد أوتوماتيك
    final resourceId = _resourceId ?? resources.first.id;
    final today = _today(b);
    final day = _day ?? today;
    final slots = ref.watch(
      slotsProvider((resourceId: resourceId, serviceId: service.id, date: day, timezone: b.timezone)),
    );

    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 8),
      children: [
        Padding(padding: const EdgeInsets.symmetric(horizontal: 20), child: _summary(l, b, service)),

        // لو فيه أكتر من دكتور/كوافير/ملعب، العميل يختار
        if (resources.length > 1) ...[
          const SizedBox(height: 24),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Text(l.chooseResource(b.type), style: theme.textTheme.titleMedium),
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Wrap(spacing: 8, runSpacing: 8, children: [
              for (final r in resources)
                _Pick(
                  label: l.pick(r.name, r.nameEn),
                  selected: r.id == resourceId,
                  onTap: () => setState(() {
                    _resourceId = r.id;
                    _slot = null;
                  }),
                ),
            ]),
          ),
        ],

        const SizedBox(height: 24),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Text(l.monthYear(day), style: theme.textTheme.titleMedium),
        ),
        const SizedBox(height: 12),
        _DayStrip(
          first: today,
          selected: day,
          onSelected: (d) => setState(() {
            _day = d;
            _slot = null;
          }),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
          child: AsyncView(
            value: slots,
            onRetry: () => ref.invalidate(slotsProvider),
            builder: (list) => list.isEmpty ? _full(l, b, service) : _slots(l, list),
          ),
        ),
      ],
    );
  }

  // هو ملخص الخدمه فوق الشاشه بصوره صغيره
  Widget _summary(L10n l, Business b, Service service) {
    final theme = Theme.of(context);
    return Row(children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: SizedBox(width: 76, height: 76, child: BusinessCover(type: b.type, imageUrl: b.imageUrl, iconSize: 28)),
      ),
      const SizedBox(width: 14),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(l.pick(service.name, service.nameEn), style: theme.textTheme.titleMedium),
          Text(l.pick(b.name, b.nameEn)),
          Text(
            '${l.minutes(service.durationMinutes)}  ·  ${l.money(service.price, b.currency)}',
            style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
          ),
        ]),
      ),
    ]);
  }

  // ⭐ مفيش مواعيد؟ بدل ما العميل يمشي، نعرض عليه قائمة الانتظار الذكية
  Widget _full(L10n l, Business b, Service service) => EmptyView(
        icon: Icons.hourglass_empty_rounded,
        message: l.dayFull,
        hint: l.dayFullHint,
        action: FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(200, 48)),
          onPressed: () => _joinWaitlist(b, service),
          child: Text(l.joinWaitlist),
        ),
      );

  Widget _slots(L10n l, List<Slot> list) {
    final theme = Theme.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (final entry in groupSlotsByPeriod(list).entries) ...[
        Text(l.period(entry.key), style: theme.textTheme.titleSmall),
        const SizedBox(height: 10),
        LayoutBuilder(builder: (context, box) {
          // 3 مواعيد فى الصف، و بنطرح مسافتين كل واحده 8
          final width = (box.maxWidth - 16) / 3;
          return Wrap(spacing: 8, runSpacing: 8, children: [
            for (final slot in entry.value)
              SizedBox(
                width: width,
                child: _Pick(
                  label: l.time(slot.startsAt),
                  selected: _slot?.startsAt == slot.startsAt,
                  onTap: () => setState(() => _slot = slot),
                ),
              ),
          ]);
        }),
        const SizedBox(height: 22),
      ],
    ]);
  }

  Widget _bottomBar(L10n l, Business b, Service service, String resourceId) {
    final theme = Theme.of(context);
    final slot = _slot;
    return BottomActionBar(
      child: Row(children: [
        Expanded(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(l.money(service.price, b.currency), style: theme.textTheme.titleMedium?.copyWith(fontSize: 18)),
            Text(
              slot == null ? l.pickATime : l.dayTime(slot.startsAt),
              style: TextStyle(fontSize: 13, color: theme.colorScheme.onSurfaceVariant),
            ),
          ]),
        ),
        const SizedBox(width: 12),
        BusyButton(
          busy: _busy,
          label: l.review,
          style: FilledButton.styleFrom(minimumSize: const Size(132, 52)),
          onPressed: slot == null ? null : () => _confirm(l, b, service, resourceId, slot),
        ),
      ]),
    );
  }

  Future<void> _joinWaitlist(Business b, Service service) async {
    try {
      await ref.read(bookingRepoProvider).joinWaitlist(
            businessId: b.id,
            serviceId: service.id,
            // resourceId: null = أي حد فاضي ينفع — بيزود فرصة العميل
            resourceId: null,
            date: _day ?? _today(b),
          );
      if (mounted) showSnack(context, context.l10n.waitlistJoined);
    } catch (e) {
      if (mounted) showSnack(context, context.l10n.error(e));
    }
  }

  Future<void> _confirm(L10n l, Business b, Service service, String resourceId, Slot slot) async {
    final repo = ref.read(bookingRepoProvider);
    final notes = TextEditingController();
    setState(() => _busy = true);
    try {
      // بنجيب العربون المتوقع من السيرفر قبل ما العميل يأكد (شفافية = ثقة)
      final preview = await repo.previewDeposit(b.id, service.price);
      if (!mounted) return;
      final confirmed = await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (ctx) => SingleChildScrollView(
          // viewInsets.bottom = ارتفاع الكيبورد، عشان الشيت يطلع فوقه
          padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.of(ctx).viewInsets.bottom + 20),
          child: _ConfirmSheet(business: b, service: service, slot: slot, preview: preview, notes: notes),
        ),
      );
      if (confirmed != true || !mounted) return;

      final booking = await repo.book(
        resourceId: resourceId,
        serviceId: service.id,
        startsAt: slot.startsAt,
        notes: notes.text.trim().isEmpty ? null : notes.text.trim(),
      );
      // من غير await لان الحجز تم خلاص، و طلب الاذن او خطا فى التذكير مايصحش يوقف الشاشه
      NotificationService.instance.scheduleBookingReminders(
        l10n: l,
        bookingId: booking['id'] as String,
        placeName: l.pick(b.name, b.nameEn),
        startsAt: slot.startsAt,
      ).ignore();
      ref.invalidate(myBookingsProvider);
      if (!mounted) return;
      final needsDeposit = booking['status'] == 'pending_deposit';
      showSnack(context, needsDeposit ? l.bookedPendingDeposit : l.booked);
      context.go('/my-bookings');
    } on SlotTakenException catch (e) {
      // حد سبقه في نفس اللحظة: نحدّث المواعيد عشان الميعاد ده يختفي
      ref.invalidate(slotsProvider);
      if (!mounted) return;
      setState(() => _slot = null);
      showSnack(context, l.error(e));
    } catch (e) {
      if (mounted) showSnack(context, l.error(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
}

// هو شريط الايام اللى بيتسحب بالعرض، من النهارده لحد اخر يوم متاح للحجز
class _DayStrip extends StatelessWidget {
  const _DayStrip({required this.first, required this.selected, required this.onSelected});
  final DateTime first;
  final DateTime selected;
  final ValueChanged<DateTime> onSelected;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      height: 78,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        itemCount: _bookingWindowDays + 1,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          // بنزود الايام من DateTime نفسه مش من Duration عشان تغيير التوقيت الصيفى مايكررش يوم
          final day = DateTime(first.year, first.month, first.day + i);
          final on = day == selected;
          return Semantics(
            button: true,
            selected: on,
            label: l.day(day),
            excludeSemantics: true,
            child: Material(
              color: on ? scheme.primary : scheme.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: on ? scheme.primary : scheme.outlineVariant),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => onSelected(day),
                child: Container(
                  constraints: const BoxConstraints(minWidth: 62),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Text(
                      l.weekday(day),
                      style: TextStyle(fontSize: 12, color: on ? scheme.onPrimary : scheme.onSurfaceVariant),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${day.day}',
                      style: TextStyle(
                        fontSize: 19,
                        height: 1.2,
                        fontWeight: FontWeight.w700,
                        color: on ? scheme.onPrimary : scheme.onSurface,
                      ),
                    ),
                  ]),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

// هو زرار اختيار لـ الميعاد او الدكتور، و المختار بيبقى كحلى
class _Pick extends StatelessWidget {
  const _Pick({required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      selected: selected,
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 46),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          backgroundColor: selected ? scheme.secondary : null,
          foregroundColor: selected ? scheme.onSecondary : scheme.onSurface,
          side: BorderSide(color: selected ? scheme.secondary : scheme.outlineVariant),
        ),
        onPressed: onTap,
        child: Text(label, maxLines: 1),
      ),
    );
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
    final l = context.l10n;
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final tier = tierOf(preview.score);
    final how = l.pick(preview.instructions, business.depositInstructionsEn);

    Widget line(String label, String value) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(children: [
            Text(label, style: TextStyle(color: muted)),
            const SizedBox(width: 16),
            Expanded(
              child: Text(value, textAlign: TextAlign.end, style: const TextStyle(fontWeight: FontWeight.w600)),
            ),
          ]),
        );

    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(l.reviewBooking, style: theme.textTheme.titleLarge),
      const SizedBox(height: 14),
      Text(l.pick(business.name, business.nameEn), style: theme.textTheme.titleMedium),
      const SizedBox(height: 2),
      Text(
        '${l.pick(service.name, service.nameEn)}  ·  ${l.minutes(service.durationMinutes)}',
        style: TextStyle(color: muted),
      ),
      const SizedBox(height: 2),
      Text('${l.day(slot.startsAt)}  ·  ${l.time(slot.startsAt)}', style: TextStyle(color: muted)),
      const SizedBox(height: 14),
      const Divider(),
      const SizedBox(height: 8),
      line(l.price, l.money(service.price, business.currency)),
      line(l.deposit, preview.deposit == 0 ? l.noDeposit : l.money(preview.deposit, business.currency)),
      const SizedBox(height: 8),

      // ⭐ كارت درع الغياب: بيوري العميل درجته وليه عليه عربون أو لأ
      if (business.depositPolicy != DepositPolicy.off)
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: theme.colorScheme.primaryContainer,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(l.tier(tier), style: theme.textTheme.titleSmall)),
              StatusPill(label: l.reliability(preview.score), color: tier.color),
            ]),
            const SizedBox(height: 6),
            Text(l.tierHint(tier)),
            if (preview.deposit > 0 && how.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(how, style: const TextStyle(fontWeight: FontWeight.w600)),
            ],
          ]),
        ),
      const SizedBox(height: 14),
      TextField(controller: notes, decoration: InputDecoration(hintText: l.notesHint)),
      const SizedBox(height: 16),
      FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(l.confirmBooking)),
    ]);
  }
}
