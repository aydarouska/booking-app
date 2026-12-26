// هو ملف لـ زرار تغيير اللغه و هو بيظهر فى شاشه الدخول و الرئيسيه و حسابى
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/l10n.dart';
import '../l10n/locale_controller.dart';
import '../theme/app_theme.dart';

// هى النسخه الصغيره اللى بتظهر فوق الهيدر الكحلى
class LanguageToggle extends ConsumerWidget {
  const LanguageToggle({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = ref.watch(localeProvider).languageCode;

    Widget option(String code, String label, String fullName) {
      final selected = current == code;
      return Semantics(
        button: true,
        selected: selected,
        label: fullName,
        excludeSemantics: true,
        child: InkWell(
          borderRadius: BorderRadius.circular(99),
          onTap: () => ref.read(localeProvider.notifier).set(code),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            constraints: const BoxConstraints(minWidth: 46, minHeight: 36),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? Colors.white : Colors.transparent,
              borderRadius: BorderRadius.circular(99),
            ),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                height: 1.2,
                fontWeight: FontWeight.w700,
                color: selected ? const Color(0xFF1B1D28) : Colors.white,
              ),
            ),
          ),
        ),
      );
    }

    return Tooltip(
      message: context.l10n.language,
      child: Material(
        color: Colors.white.withAlpha(36),
        borderRadius: BorderRadius.circular(99),
        // الترتيب ثابت EN ثم ع فى اللغتين عشان الزرار مايتنقلش تحت صباع المستخدم
        child: Padding(
          padding: const EdgeInsets.all(3),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            textDirection: TextDirection.ltr,
            children: [option('en', 'EN', 'English'), option('ar', 'ع', 'العربية')],
          ),
        ),
      ),
    );
  }
}

// هو اسم التطبيق فى الهيدر و النقطه بلون ال accent
class Wordmark extends StatelessWidget {
  const Wordmark({super.key});

  @override
  Widget build(BuildContext context) => Text.rich(
        TextSpan(
          text: context.l10n.appName,
          children: [TextSpan(text: '.', style: TextStyle(color: AppTheme.palette.accent))],
        ),
        style: Theme.of(context).textTheme.titleLarge?.copyWith(color: Colors.white, fontSize: 24),
      );
}
