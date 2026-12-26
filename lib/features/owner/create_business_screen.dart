import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/l10n.dart';
import '../../core/widgets/common.dart';
import '../../data/models/business.dart';
import '../../providers/providers.dart';

/// إضافة مكان جديد — بعد الحفظ السيرفر بيجهزه بخدمات ومواعيد عمل افتراضية
class CreateBusinessScreen extends ConsumerStatefulWidget {
  const CreateBusinessScreen({super.key});

  @override
  ConsumerState<CreateBusinessScreen> createState() => _CreateBusinessScreenState();
}

class _CreateBusinessScreenState extends ConsumerState<CreateBusinessScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _city = TextEditingController();
  final _address = TextEditingController();
  final _phone = TextEditingController();
  final _deposit = TextEditingController(text: '10');
  final _instructions = TextEditingController();

  BusinessType _type = BusinessType.clinic;
  DepositPolicy _policy = DepositPolicy.smart;
  int _slotMinutes = 30;
  bool _saving = false;

  @override
  void dispose() {
    for (final c in [_name, _city, _address, _phone, _deposit, _instructions]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await ref.read(ownerRepoProvider).createBusiness(
            name: _name.text.trim(),
            type: _type,
            city: _city.text.trim(),
            address: _address.text.trim(),
            phone: _phone.text.trim(),
            slotMinutes: _slotMinutes,
            depositPolicy: _policy,
            baseDeposit: double.tryParse(_deposit.text) ?? 0,
            depositInstructions: _instructions.text.trim().isEmpty ? null : _instructions.text.trim(),
          );
      ref.invalidate(ownerBusinessesProvider);
      if (!mounted) return;
      showSnack(context, context.l10n.placeAdded);
      context.pop();
    } catch (e) {
      if (mounted) showSnack(context, context.l10n.error(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String? _required(String? v) => (v == null || v.trim().isEmpty) ? context.l10n.required : null;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final muted = TextStyle(color: theme.colorScheme.onSurfaceVariant);
    const gap = SizedBox(height: 12);

    return Scaffold(
      appBar: AppBar(title: Text(l.addPlace)),
      bottomNavigationBar: BottomActionBar(child: BusyButton(busy: _saving, label: l.save, onPressed: _save)),
      body: Form(
        key: _formKey,
        child: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 32), children: [
          Text(l.placeType, style: theme.textTheme.titleMedium),
          gap,
          // Wrap عشان الخمس انواع ينزلوا سطر تانى على الموبايلات الصغيره
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final t in BusinessType.values)
              ChoiceChip(
                avatar: Icon(t.icon, size: 18),
                showCheckmark: false,
                label: Text(l.businessTypeOne(t)),
                selected: _type == t,
                onSelected: (_) => setState(() {
                  _type = t;
                  // الملاعب عادة بالساعة، فبنخلي البداية كل نص ساعة كقيمة مناسبة
                  if (t == BusinessType.court) _slotMinutes = 30;
                }),
              ),
          ]),
          const SizedBox(height: 28),
          Text(l.placeDetails, style: theme.textTheme.titleMedium),
          gap,
          TextFormField(controller: _name, decoration: InputDecoration(labelText: l.placeName), validator: _required),
          gap,
          TextFormField(controller: _city, decoration: InputDecoration(labelText: l.city), validator: _required),
          gap,
          TextFormField(controller: _address, decoration: InputDecoration(labelText: l.address), validator: _required),
          gap,
          TextFormField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            decoration: InputDecoration(labelText: l.placePhone),
          ),
          gap,
          DropdownButtonFormField<int>(
            initialValue: _slotMinutes,
            // key: عشان القيمه المعروضه تتحدث لما النوع يغير المده لوحده
            key: ValueKey(_slotMinutes),
            decoration: InputDecoration(labelText: l.slotEvery),
            items: [for (final m in const [15, 30, 60]) DropdownMenuItem(value: m, child: Text(l.minutes(m)))],
            onChanged: (v) => setState(() => _slotMinutes = v ?? 30),
          ),
          const SizedBox(height: 28),
          Text(l.shield, style: theme.textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(l.shieldHint, style: muted),
          const SizedBox(height: 8),
          RadioGroup<DepositPolicy>(
            groupValue: _policy,
            onChanged: (v) => setState(() => _policy = v!),
            child: Column(children: [
              for (final p in DepositPolicy.values)
                RadioListTile<DepositPolicy>(
                  contentPadding: EdgeInsets.zero,
                  value: p,
                  title: Text(l.depositPolicy(p)),
                ),
            ]),
          ),
          if (_policy != DepositPolicy.off) ...[
            const SizedBox(height: 8),
            TextFormField(
              controller: _deposit,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: l.baseDeposit(Business.defaultCurrency)),
              validator: (v) => (double.tryParse(v ?? '') ?? -1) < 0 ? l.numberError : null,
            ),
            gap,
            TextFormField(
              controller: _instructions,
              decoration: InputDecoration(labelText: l.depositHow, hintText: l.depositHowHint),
            ),
          ],
        ]),
      ),
    );
  }
}
