import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/l10n.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/language_toggle.dart';
import '../../core/widgets/status_bar_on.dart';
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
          showSnack(context, context.l10n.accountCreated);
          setState(() => _isSignUp = false);
        }
      } else {
        await repo.signIn(_email.text, _password.text);
      }
      // مش محتاجين نعمل navigate — الـ router بيسمع تغيير حالة الدخول وبيحولنا لوحده
    } catch (e) {
      if (mounted) showSnack(context, context.l10n.error(e));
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
    // بناخد ال router قبل الدخول لان الشاشه دى بتتقفل اول ما الدخول ينجح
    final router = ref.read(routerProvider);
    final auth = ref.read(supabaseProvider).auth;
    await _submit();
    // صاحب المكان بيدخل على لوحه التحكم على طول عشان يشوف اهم حاجه تخصه
    if (owner && auth.currentSession != null) router.go('/owner');
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Scaffold(
      body: SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          // ---------- الهيدر ----------
          StatusBarOn(
            background: Brightness.dark,
            child: Container(
              color: AppTheme.palette.deep,
              padding: EdgeInsets.fromLTRB(24, MediaQuery.paddingOf(context).top + 20, 24, 36),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Wordmark(), LanguageToggle()]),
                const SizedBox(height: 36),
                Text(l.tagline, style: theme.textTheme.headlineMedium?.copyWith(color: Colors.white, fontSize: 32)),
              ]),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 28, 24, 32),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              // ---------- التجربه بضغطه واحده ----------
              Text(l.tryDemo, style: theme.textTheme.titleLarge),
              const SizedBox(height: 2),
              Text(l.tryDemoHint, style: TextStyle(color: scheme.onSurfaceVariant)),
              const SizedBox(height: 14),
              _demoCard(Icons.search_rounded, l.asCustomer, l.asCustomerHint, owner: false),
              const SizedBox(height: 10),
              _demoCard(Icons.insights_rounded, l.asOwner, l.asOwnerHint, owner: true),
              const SizedBox(height: 28),
              Row(children: [
                const Expanded(child: Divider()),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text(l.orUseAccount, style: TextStyle(color: scheme.onSurfaceVariant)),
                ),
                const Expanded(child: Divider()),
              ]),
              const SizedBox(height: 24),
              _form(l),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _demoCard(IconData icon, String title, String hint, {required bool owner}) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return AppCard(
      margin: EdgeInsets.zero,
      padding: const EdgeInsets.all(14),
      onTap: _loading ? null : () => _demoLogin(owner: owner),
      child: Row(children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: owner ? scheme.secondary : scheme.primary,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(icon, color: owner ? scheme.onSecondary : scheme.onPrimary),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: theme.textTheme.titleMedium),
            Text(hint, style: TextStyle(color: scheme.onSurfaceVariant)),
          ]),
        ),
        const Icon(Icons.chevron_right),
      ]),
    );
  }

  Widget _form(L10n l) {
    return Form(
      key: _formKey,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (_isSignUp) ...[
          SegmentedButton<bool>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(value: false, label: Text(l.iAmCustomer)),
              ButtonSegment(value: true, label: Text(l.iAmOwner)),
            ],
            selected: {_isOwner},
            onSelectionChanged: (s) => setState(() => _isOwner = s.first),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _name,
            decoration: InputDecoration(labelText: l.name),
            validator: (v) => (v == null || v.trim().length < 2) ? l.nameError : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            textDirection: TextDirection.ltr,
            decoration: InputDecoration(labelText: l.phone),
            // رقم مصري (01 وبعدها 9 أرقام) أو رقم دولي بيبدأ بـ + وكود الدولة
            validator: (v) => RegExp(r'^(01\d{9}|\+\d{8,15})$').hasMatch(v?.trim() ?? '') ? null : l.phoneError,
          ),
          const SizedBox(height: 12),
        ],
        TextFormField(
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          textDirection: TextDirection.ltr,
          decoration: InputDecoration(labelText: l.email),
          validator: (v) => (v != null && v.contains('@')) ? null : l.emailError,
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: _password,
          obscureText: true,
          textDirection: TextDirection.ltr,
          decoration: InputDecoration(labelText: l.password),
          validator: (v) => (v != null && v.length >= 6) ? null : l.passwordError,
        ),
        const SizedBox(height: 20),
        BusyButton(busy: _loading, label: _isSignUp ? l.signUp : l.signIn, onPressed: _submit),
        const SizedBox(height: 8),
        TextButton(
          onPressed: () => setState(() => _isSignUp = !_isSignUp),
          child: Text(_isSignUp ? l.toSignIn : l.toSignUp),
        ),
      ]),
    );
  }
}
