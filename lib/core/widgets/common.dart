import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// كارت بشكل موحد في التطبيق كله (حواف دايرية + إطار خفيف)
class AppCard extends StatelessWidget {
  const AppCard({super.key, required this.child, this.onTap, this.padding = const EdgeInsets.all(16)});

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      elevation: 0,
      margin: const EdgeInsets.symmetric(vertical: 6),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      // clipBehavior عشان تأثير الضغط (ripple) مايطلعش برا الحواف الدايرية
      clipBehavior: Clip.antiAlias,
      child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
    );
  }
}

/// بيعرض AsyncValue بتاع Riverpod: تحميل / خطأ / بيانات — بدل ما نكرر الـ when في كل شاشة
class AsyncView<T> extends StatelessWidget {
  const AsyncView({super.key, required this.value, required this.builder, this.onRetry});

  final AsyncValue<T> value;
  final Widget Function(T data) builder;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return value.when(
      data: builder,
      loading: () => const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator())),
      error: (e, _) => ErrorView(message: friendlyError(e), onRetry: onRetry),
    );
  }
}

class ErrorView extends StatelessWidget {
  const ErrorView({super.key, required this.message, this.onRetry});
  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.error_outline, size: 48),
          const SizedBox(height: 12),
          Text(message, textAlign: TextAlign.center),
          if (onRetry != null) ...[
            const SizedBox(height: 12),
            OutlinedButton(onPressed: onRetry, child: const Text('حاول تاني')),
          ],
        ]),
      ),
    );
  }
}

class EmptyView extends StatelessWidget {
  const EmptyView({super.key, required this.icon, required this.message, this.action});
  final IconData icon;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 56, color: Theme.of(context).colorScheme.outline),
          const SizedBox(height: 12),
          Text(message, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyLarge),
          if (action != null) ...[const SizedBox(height: 16), action!],
        ]),
      ),
    );
  }
}

/// بيحول أكواد الأخطاء اللي جاية من دوال قاعدة البيانات (raise exception 'SLOT_TAKEN')
/// لرسايل عربي مفهومة للمستخدم
String friendlyError(Object e) {
  final text = e.toString();
  const map = {
    'SLOT_TAKEN': 'الميعاد ده لسه اتحجز حالاً 😅 اختار ميعاد تاني',
    'SLOT_IN_PAST': 'الميعاد ده عدّى خلاص',
    'OFFER_EXPIRED': 'للأسف وقت تأكيد الميعاد خلص وراح للي بعدك',
    'NOT_CANCELLABLE': 'الحجز ده مينفعش يتلغي',
    'TOO_EARLY': 'ماينفعش تسجل الحالة دي قبل ميعاد الحجز',
    'FORBIDDEN': 'مش مسموح لك تعمل ده',
    'Invalid login credentials': 'الإيميل أو الباسورد غلط',
    'User already registered': 'الإيميل ده عنده حساب بالفعل',
  };
  for (final entry in map.entries) {
    if (text.contains(entry.key)) return entry.value;
  }
  return 'حصلت مشكلة، اتأكد من النت وحاول تاني';
}

void showSnack(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}
