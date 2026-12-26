import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/l10n/l10n.dart';
import 'core/l10n/locale_controller.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/status_bar_on.dart';

class HagzyApp extends ConsumerWidget {
  const HagzyApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    final locale = ref.watch(localeProvider);
    return MaterialApp.router(
      onGenerateTitle: (context) => context.l10n.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(locale.languageCode),
      darkTheme: AppTheme.dark(locale.languageCode),
      // بيمشي مع إعداد الموبايل (فاتح/غامق)
      themeMode: ThemeMode.system,
      routerConfig: router,
      // لون الساعه و البطاريه فوق: غامق مع الفاتح و العكس، و الهيدر الكحلى بيغيره لنفسه
      builder: (context, child) => StatusBarOn(
        background: Theme.of(context).brightness,
        child: _PhoneFrame(child: child!),
      ),
      // الانجليزى هو الافتراضى، و اختيار العربى بيقلب التطبيق كله من اليمين للشمال لوحده
      locale: locale,
      supportedLocales: L10n.supported,
      localizationsDelegates: const [
        L10n.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
    );
  }
}

// التطبيق متصمم للموبايل، فعلى شاشه الكمبيوتر بيظهر بعرض موبايل فى النص بحواف دايريه
// و على الموبايل نفسه بياخد الشاشه كلها من غير اى تغيير
class _PhoneFrame extends StatelessWidget {
  const _PhoneFrame({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    if (size.width <= 560) return child;
    final margin = size.height > 700 ? 24.0 : 0.0;
    return ColoredBox(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: Center(
        child: Container(
          width: 440,
          margin: EdgeInsets.symmetric(vertical: margin),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(margin == 0 ? 0 : 32)),
          // بنبلغ الشاشات بالعرض الحقيقى للاطار بدل عرض شاشه الكمبيوتر
          child: MediaQuery(
            data: MediaQuery.of(context).copyWith(size: Size(440, size.height - margin * 2)),
            child: child,
          ),
        ),
      ),
    );
  }
}
