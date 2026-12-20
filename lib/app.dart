import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';

class HagzyApp extends ConsumerWidget {
  const HagzyApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    return MaterialApp.router(
      title: 'حجزي',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      // بيمشي مع إعداد الموبايل (فاتح/غامق)
      themeMode: ThemeMode.system,
      routerConfig: router,
      // التطبيق متصمم للموبايل، فعلى شاشة الكمبيوتر (نسخة الويب) بنخليه بعرض موبايل في النص
      // بدل ما الكروت تتمط على الشاشة كلها. على الموبايل نفسه العرض أصلاً أقل من 480 فمفيش تأثير.
      builder: (context, child) => ColoredBox(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: child,
          ),
        ),
      ),
      // العربي أولاً = التطبيق كله بيتقلب من اليمين للشمال أوتوماتيك
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
    );
  }
}
