import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/widgets/common.dart';
import '../../providers/providers.dart';

/// شاشة واحدة للدخول وعمل حساب جديد (بنبدّل بينهم بزرار)
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _name = TextEditingController();
  final _phone = TextEditingController();

  bool _isSignUp = false;
  bool _isOwner = false;
  bool _loading = false;

  @override
  void dispose() {
    for (final c in [_email, _password, _name, _phone]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    // validate() بيشغل كل validators ولو فيه خانة غلط بيوقف ويوريها باللون الأحمر
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    final repo = ref.read(authRepoProvider);
    try {
      if (_isSignUp) {
        await repo.signUp(
          email: _email.text,
          password: _password.text,
          fullName: _name.text.trim(),
          phone: _phone.text.trim(),
          isOwner: _isOwner,
        );
        // لو "Confirm email" شغال في Supabase، الحساب بيتعمل بس من غير جلسة لحد ما يأكد الإيميل
        if (ref.read(supabaseProvider).auth.currentSession == null && mounted) {
          showSnack(context, 'اتعمل الحساب ✅ افتح الإيميل وأكّد، وبعدين ادخل');
          setState(() => _isSignUp = false);
        }
      } else {
        await repo.signIn(_email.text, _password.text);
      }
      // مش محتاجين نعمل navigate — الـ router بيسمع تغيير حالة الدخول وبيحولنا لوحده
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e));
    } finally {
      // mounted: نتأكد إن الشاشة لسه موجودة قبل setState (ممكن تكون اتقفلت بعد الدخول)
      if (mounted) setState(() => _loading = false);
    }
  }

  /// دخول بضغطة واحدة بحساب تجريبي — معمول عشان اللي بيجرّب التطبيق من البورتفوليو
  /// مايحتاجش يعمل حساب ويأكد إيميل. الحسابات دي متسجلة في قاعدة البيانات
  /// وباسوردها منشور عمداً في صفحة التجربة والـ README (مفيهاش أي بيانات حقيقية).
  Future<void> _demoLogin({required bool owner}) async {
    _email.text = owner ? 'owner@demo.app' : 'customer@demo.app';
    _password.text = 'Demo@12345';
    // لو كان مفتوح على "حساب جديد" نرجّعه لوضع الدخول عشان _submit تعمل signIn مش signUp
    setState(() => _isSignUp = false);
    await _submit();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Form(
              key: _formKey,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Icon(Icons.event_available, size: 72, color: scheme.primary),
                const SizedBox(height: 8),
                Text('حجزي', textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineMedium),
                Text('احجز دكتورك، الكوافير، أو الملعب في ثواني',
                    textAlign: TextAlign.center, style: TextStyle(color: scheme.outline)),
                const SizedBox(height: 32),
                if (_isSignUp) ...[
                  TextFormField(
                    controller: _name,
                    decoration: const InputDecoration(labelText: 'الاسم', prefixIcon: Icon(Icons.person_outline)),
                    validator: (v) => (v == null || v.trim().length < 2) ? 'اكتب اسمك' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _phone,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(labelText: 'رقم الموبايل', prefixIcon: Icon(Icons.phone_outlined)),
                    // رقم مصري: 11 رقم ويبدأ بـ 01
                    validator: (v) => RegExp(r'^01\d{9}$').hasMatch(v?.trim() ?? '') ? null : 'رقم موبايل مصري صحيح (11 رقم)',
                  ),
                  const SizedBox(height: 12),
                ],
                TextFormField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  textDirection: TextDirection.ltr,
                  decoration: const InputDecoration(labelText: 'الإيميل', prefixIcon: Icon(Icons.email_outlined)),
                  validator: (v) => (v != null && v.contains('@')) ? null : 'إيميل غير صحيح',
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _password,
                  obscureText: true,
                  textDirection: TextDirection.ltr,
                  decoration: const InputDecoration(labelText: 'الباسورد', prefixIcon: Icon(Icons.lock_outline)),
                  validator: (v) => (v != null && v.length >= 6) ? null : '6 حروف على الأقل',
                ),
                if (_isSignUp) ...[
                  const SizedBox(height: 16),
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: false, label: Text('أنا عميل'), icon: Icon(Icons.person)),
                      ButtonSegment(value: true, label: Text('صاحب مكان'), icon: Icon(Icons.store)),
                    ],
                    selected: {_isOwner},
                    onSelectionChanged: (s) => setState(() => _isOwner = s.first),
                  ),
                ],
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: _loading ? null : _submit,
                  child: _loading
                      ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))
                      : Text(_isSignUp ? 'اعمل حساب' : 'دخول'),
                ),
                TextButton(
                  onPressed: () => setState(() => _isSignUp = !_isSignUp),
                  child: Text(_isSignUp ? 'عندك حساب؟ ادخل' : 'أول مرة؟ اعمل حساب جديد'),
                ),
                const SizedBox(height: 8),
                const Divider(),
                Text('أو جرّب التطبيق على طول بحساب تجريبي',
                    textAlign: TextAlign.center, style: TextStyle(color: scheme.outline)),
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _loading ? null : () => _demoLogin(owner: false),
                      icon: const Icon(Icons.person),
                      label: const Text('جرّب كعميل'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _loading ? null : () => _demoLogin(owner: true),
                      icon: const Icon(Icons.store),
                      label: const Text('جرّب كصاحب مكان'),
                    ),
                  ),
                ]),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
