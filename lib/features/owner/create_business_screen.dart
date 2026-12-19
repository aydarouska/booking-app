import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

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
  final _deposit = TextEditingController(text: '50');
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
      showSnack(context, 'مكانك جاهز ✅ ضفنالك خدمات ومواعيد افتراضية تقدر تعدلها');
      context.pop();
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String? _required(String? v) => (v == null || v.trim().isEmpty) ? 'مطلوب' : null;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('ضيف مكانك')),
      body: Form(
        key: _formKey,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          SegmentedButton<BusinessType>(
            segments: [
              for (final t in BusinessType.values) ButtonSegment(value: t, label: Text(t.label), icon: Icon(t.icon)),
            ],
            selected: {_type},
            onSelectionChanged: (s) => setState(() {
              _type = s.first;
              // الملاعب عادة بالساعة، فبنخلي البداية كل نص ساعة كقيمة مناسبة
              _slotMinutes = _type == BusinessType.court ? 30 : _slotMinutes;
            }),
          ),
          const SizedBox(height: 12),
          TextFormField(controller: _name, decoration: const InputDecoration(labelText: 'اسم المكان'), validator: _required),
          const SizedBox(height: 12),
          TextFormField(controller: _city, decoration: const InputDecoration(labelText: 'المدينة / المنطقة'), validator: _required),
          const SizedBox(height: 12),
          TextFormField(controller: _address, decoration: const InputDecoration(labelText: 'العنوان بالتفصيل'), validator: _required),
          const SizedBox(height: 12),
          TextFormField(controller: _phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'رقم التليفون')),
          const SizedBox(height: 12),
          DropdownButtonFormField<int>(
            value: _slotMinutes,
            decoration: const InputDecoration(labelText: 'المواعيد تبدأ كل'),
            items: const [
              DropdownMenuItem(value: 15, child: Text('ربع ساعة')),
              DropdownMenuItem(value: 30, child: Text('نص ساعة')),
              DropdownMenuItem(value: 60, child: Text('ساعة')),
            ],
            onChanged: (v) => setState(() => _slotMinutes = v ?? 30),
          ),
          const SizedBox(height: 20),
          Text('🛡️ درع الغياب', style: Theme.of(context).textTheme.titleMedium),
          const Text('العربون الذكي بيعفي العميل الملتزم من العربون، ويطلبه بس من اللي عنده غياب أو إلغاء متأخر.'),
          const SizedBox(height: 8),
          for (final p in DepositPolicy.values)
            RadioListTile<DepositPolicy>(
              contentPadding: EdgeInsets.zero,
              value: p,
              groupValue: _policy,
              title: Text(p.label),
              onChanged: (v) => setState(() => _policy = v!),
            ),
          if (_policy != DepositPolicy.off) ...[
            TextFormField(
              controller: _deposit,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'العربون الأساسي (ج.م)'),
              validator: (v) => (double.tryParse(v ?? '') ?? -1) < 0 ? 'رقم صحيح' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _instructions,
              decoration: const InputDecoration(labelText: 'طريقة دفع العربون', hintText: 'مثلاً: InstaPay على 01xxxxxxxxx'),
            ),
          ],
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: _saving
                ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('حفظ'),
          ),
        ]),
      ),
    );
  }
}
