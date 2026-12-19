import 'package:flutter/material.dart';

/// الألوان والخطوط في مكان واحد — لو عايز تغير لون التطبيق كله غيّر seed بس
class AppTheme {
  AppTheme._();

  // لون أساسي (أخضر مائل للأزرق) — Material 3 بيطلع منه كل درجات الألوان التانية
  static const seed = Color(0xFF0E7C7B);

  static ThemeData get light => _build(Brightness.light);
  static ThemeData get dark => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final scheme = ColorScheme.fromSeed(seedColor: seed, brightness: brightness);
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      appBarTheme: AppBarTheme(
        centerTitle: true,
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        elevation: 0,
      ),
      // ملحوظة: شكل الكروت متعرف في AppCard (core/widgets) بدل cardTheme
      // لأن اسم الكلاس ده اتغير بين نسخ Flutter (CardTheme → CardThemeData) وكان هيكسر البناء
      inputDecorationTheme: InputDecorationTheme(
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        filled: true,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(48),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
    );
  }
}

/// ألوان ثابتة لحالات الحجز (بنستخدمها في كذا شاشة)
class StatusColors {
  StatusColors._();
  static const confirmed = Color(0xFF2E7D32);
  static const pending = Color(0xFFF9A825);
  static const cancelled = Color(0xFF9E9E9E);
  static const completed = Color(0xFF1565C0);
  static const noShow = Color(0xFFC62828);
}
